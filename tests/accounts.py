def boot() -> str:
    machine.wait_for_unit("multi-user.target", timeout=90)
    machine.wait_for_unit("sshd.service", timeout=30)
    machine.wait_for_unit("userborn.service", timeout=20)
    machine.succeed("findmnt -n -t tmpfs / && findmnt -n -t btrfs /persist")
    machine.succeed("mountpoint -q /var/lib/nixos && mountpoint -q /var/lib/userborn")
    machine.succeed("passwd -S root | grep -q '^root L'")
    return machine.succeed("cat /proc/sys/kernel/random/boot_id").strip()


def auth(action: str) -> bool:
    rc, output = machine.execute("LC_ALL=C expect /etc/check-login.exp " + action, timeout=50)
    machine.log(f"AUTH {action} rc={rc} {output.strip()}")
    return rc == 0


def linked() -> bool:
    rc, _ = machine.execute("test /etc/shadow -ef /persist/var/lib/nixos/shadow")
    machine.log(f"SHADOW persistent={rc == 0}")
    return rc == 0


machine.start(allow_reboot=True)
first = boot()
host_key = "cat /persist/ssh/ssh_host_ed25519_key.pub"
identity = machine.succeed(host_key)
machine.succeed("grep -Fxf /etc/expected-laptop.pub /etc/ssh/authorized_keys.d/wallyhao")
machine.succeed(
    "ssh-keygen -q -t ed25519 -N '' -f /tmp/testkey && "
    "install -d -m700 -o wallyhao -g users /home/wallyhao/.ssh && "
    "install -m600 -o wallyhao -g users /tmp/testkey.pub /home/wallyhao/.ssh/authorized_keys"
)
machine.succeed(
    "ssh -o StrictHostKeyChecking=accept-new -o BatchMode=yes "
    "-i /tmp/testkey wallyhao@127.0.0.1 id -un | grep -x wallyhao"
)
assert linked()
assert auth("change")
after_change = linked()
assert auth("new")
assert auth("reject")
machine.succeed("touch /etc/volatile-test /persist/durable-test; sync")
machine.reboot()
second = boot()
assert identity == machine.succeed(host_key)
assert first != second
machine.succeed("test ! -e /etc/volatile-test && test -f /persist/durable-test")
after_boot = linked()
new_valid = auth("new")
old_rejected = auth("reject")
if not new_valid:
    assert auth("old")
assert after_change and after_boot and new_valid and old_rejected
machine.succeed("systemctl restart userborn.service")
assert linked() and auth("new") and auth("reject")
machine.reboot()
assert boot() != second
assert linked() and auth("new") and auth("reject")
machine.shutdown()
assert "ordering cycle" not in machine.get_console_log()
