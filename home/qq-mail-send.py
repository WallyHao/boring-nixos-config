"""Compose plain-text mail for the private, fixed enrolled recipient."""
import email.message
import email.policy
import email.utils
import json
import os
import re
import resource
import smtplib
import ssl
import stat
import sys

MAX_BODY = 65536
ADDRESS = r"[A-Za-z0-9._+-]+@(?:qq\.com|foxmail\.com|vip\.qq\.com)"


def read_private(file, max_bytes):
    # SOPS may provide symlinks; validate the actual opened file, not its name.
    with open(file, "rb") as stream:
        info = os.fstat(stream.fileno())
        if not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid() or info.st_mode & 0o077 or info.st_size > max_bytes:
            raise ValueError("invalid secret file")
        data = stream.read(max_bytes + 1)
    if len(data) > max_bytes:
        raise ValueError("invalid secret file")
    return data.decode("utf-8").strip()


def compose(sender, recipient, subject, body, reply_id=None):
    if not re.fullmatch(ADDRESS, sender, re.I) or not re.fullmatch(r"[A-Za-z0-9._+-]+@qq\.com", recipient, re.I):
        raise ValueError("invalid enrolled address")
    if not subject.strip() or len(subject) > 160 or any(ord(c) < 32 or ord(c) == 127 for c in subject):
        raise ValueError("invalid subject")
    if not body.strip() or len(body.encode("utf-8")) > MAX_BODY or "\0" in body:
        raise ValueError("invalid body")
    msg = email.message.EmailMessage(policy=email.policy.SMTP)
    msg["From"] = sender
    msg["To"] = recipient
    msg["Subject"] = subject
    msg["Date"] = email.utils.formatdate(localtime=True)
    msg["Message-ID"] = email.utils.make_msgid(domain="qq.com")
    if reply_id is not None:
        if not re.fullmatch(r"<[A-Za-z0-9._+-]{1,200}@[A-Za-z0-9.-]{1,150}>", reply_id):
            raise ValueError("invalid reply message ID")
        msg["In-Reply-To"] = reply_id
        msg["References"] = reply_id
    msg.set_content(body)
    return msg


def send(sender, auth, recipient, msg, smtp_factory=smtplib.SMTP_SSL):
    """Return a delivery class without retrying a possibly accepted message."""
    conn = None
    attempted = False
    try:
        # The credential alone never selects recipient; the envelope is fixed.
        conn = smtp_factory("smtp.qq.com", 465, context=ssl.create_default_context(), timeout=20)
        conn.ehlo()
        if "LOGIN" not in conn.esmtp_features.get("auth", "").upper().split():
            return "not_sent"
        conn.user, conn.password = sender, auth
        conn.auth("LOGIN", conn.auth_login, initial_response_ok=False)
        conn.user = conn.password = None
        attempted = True
        refused = conn.send_message(msg, from_addr=sender, to_addrs=[recipient])
        return "rejected" if refused else "accepted"
    except (smtplib.SMTPAuthenticationError, smtplib.SMTPRecipientsRefused,
            smtplib.SMTPSenderRefused, smtplib.SMTPDataError):
        return "rejected"
    except (smtplib.SMTPException, OSError, RuntimeError):
        return "uncertain" if attempted else "not_sent"
    finally:
        if conn is not None:
            conn.user = conn.password = None
            try:
                conn.close()
            except OSError:
                pass


def main():
    resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
    args = sys.argv[3:]
    usage = "Usage: qq-mail-send SUBJECT [REPLY-MESSAGE-ID] (UTF-8 body on stdin)"
    if args == ["--help"]:
        print(usage)
        return 0
    if len(args) not in (1, 2) or args[0].startswith("--"):
        print(usage, file=sys.stderr)
        return 2
    try:
        # Validate argument shape before reading stdin or private files.
        subject = args[0]
        reply_id = args[1] if len(args) == 2 else None
        if not subject.strip() or len(subject) > 160 or any(ord(c) < 32 or ord(c) == 127 for c in subject):
            raise ValueError("invalid subject")
        if reply_id is not None and not re.fullmatch(r"<[A-Za-z0-9._+-]{1,200}@[A-Za-z0-9.-]{1,150}>", reply_id):
            raise ValueError("invalid reply message ID")
        if sys.stdin.isatty():
            print("Enter the message body, then EOF (Ctrl-D).", file=sys.stderr)
        body = sys.stdin.buffer.read(MAX_BODY + 1).decode("utf-8")
        sender = read_private(sys.argv[1], 512)
        auth = read_private(sys.argv[2], 128)
        # Both launchers set this to a protected SOPS-derived file. No CLI
        # recipient, no Reply-To address, no header parsing from stdin.
        recipient = read_private(os.environ.get("QQ_MAIL_RECIPIENT_FILE", f"/run/user/{os.getuid()}/qq-mail-now/recipient"), 512)
        if not re.fullmatch(r"[A-Za-z0-9]{16}", auth):
            raise ValueError("invalid credentials")
        msg = compose(sender, recipient, subject, body, reply_id)
    except (KeyError, ValueError, OSError):
        print("Invalid input or QQ credentials unavailable.", file=sys.stderr)
        return 2
    status = send(sender, auth, recipient, msg)
    descriptions = {
        "accepted": "QQ SMTP accepted the message for the approved recipient.",
        "rejected": "QQ SMTP rejected the message; no message accepted.",
        "not_sent": "QQ SMTP connection or authentication could not complete; no send attempted.",
        "uncertain": "QQ SMTP send not confirmed. Do not retry without checking delivery."
    }
    print(json.dumps({"status": status, "message_id": str(msg["Message-ID"]), "message": descriptions[status]}))
    if status != "accepted":
        print(descriptions[status], file=sys.stderr)
    return {"accepted": 0, "rejected": 1, "not_sent": 1, "uncertain": 3}[status]


if __name__ == "__main__":
    raise SystemExit(main())
