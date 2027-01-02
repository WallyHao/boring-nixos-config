import importlib.util
import os
import pathlib
import smtplib
import tempfile
import unittest

spec = importlib.util.spec_from_file_location("send", pathlib.Path(__file__).parent.parent / "home" / "qq-mail-send.py")
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)
sender = "synthetic-sender@qq.com"
recipient = "synthetic-owner@qq.com"

class TestSend(unittest.TestCase):
    def setUp(self):
        self.msg = mod.compose(sender, recipient, "Synthetic subject", "To: malicious@example.test\nBcc: malicious@example.test", "<original@example.test>")

    def test_compose(self):
        self.assertEqual(str(self.msg["To"]), recipient)
        self.assertEqual(str(self.msg["From"]), sender)
        self.assertEqual(str(self.msg["In-Reply-To"]), "<original@example.test>")
        self.assertEqual(str(self.msg["References"]), "<original@example.test>")
        self.assertIsNone(self.msg["Cc"])
        self.assertIsNone(self.msg["Bcc"])
        self.assertRegex(str(self.msg["Message-ID"]), r"<[^<>\r\n]+@qq\.com>")
        for subject, body, reply_id in [
            ("Hello\r\nBcc: x@example.test", "body", None),
            ("subject", "", None),
            ("subject", "a" * (mod.MAX_BODY+1), None),
            ("subject", "abc\0", None),
            ("subject", "body", "invalid\r\nBCC"),
        ]:
            with self.assertRaises(ValueError):
                mod.compose(sender, recipient, subject, body, reply_id)
        with self.assertRaises(ValueError):
            mod.compose(sender, recipient+",other@example.test", "subject", "body")

    def test_private_file(self):
        with tempfile.TemporaryDirectory() as d:
            p = pathlib.Path(d)/"value"
            p.write_text("synthetic")
            p.chmod(0o400)
            self.assertEqual(mod.read_private(p, 32), "synthetic")
            p.chmod(0o644)
            with self.assertRaises(ValueError):
                mod.read_private(p, 32)

    def test_mock_smtp(self):
        for scenario, expected in [("ok","accepted"),("auth","rejected"),("recipient","rejected"),("data","rejected"),("disconnect","uncertain"),("connect","not_sent"),("method","not_sent")]:
            calls = []
            class Stub:
                esmtp_features = {"auth":"LOGIN" if scenario != "method" else "PLAIN"}
                def __init__(self, host, port, **kw):
                    self.user = self.password = None
                    self.auth_login = object()
                    assert host == "smtp.qq.com" and port == 465 and kw["context"].check_hostname
                    if scenario == "connect":
                        raise OSError()
                def ehlo(self): pass
                def auth(self, method, cb, initial_response_ok):
                    assert method == "LOGIN" and initial_response_ok is False
                    if scenario == "auth":
                        raise smtplib.SMTPAuthenticationError(535, b"fake")
                def send_message(self, msg, from_addr, to_addrs):
                    calls.append((from_addr,to_addrs))
                    assert to_addrs == [recipient] and from_addr == sender
                    if scenario == "disconnect":
                        raise smtplib.SMTPServerDisconnected()
                    if scenario == "recipient":
                        raise smtplib.SMTPRecipientsRefused({})
                    if scenario == "data":
                        raise smtplib.SMTPDataError(554,b"fake")
                    return {}
                def close(self): pass
            self.assertEqual(mod.send(sender,"synthetic",recipient,self.msg,Stub), expected)
            self.assertLessEqual(len(calls),1)
            if scenario in ("auth","connect","method"): self.assertEqual(calls,[])

if __name__ == "__main__":
    unittest.main()
