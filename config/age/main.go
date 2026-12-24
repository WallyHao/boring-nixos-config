// Private terminal prompt for the Boring age identity.
package main

import (
	"bufio"
	"bytes"
	"errors"
	"fmt"
	"io"
	"os"
	"strings"
	"unicode/utf8"

	"filippo.io/age"
	"golang.org/x/sys/unix"
	"golang.org/x/term"
)

const (
	identity = "keys.txt.age"
	group    = 4
	reset    = "\033[0m"
	gray     = "\033[38;2;@{rgb.base03}m"
	orange   = "\033[38;2;@{rgb.base0A}m"
	teal     = "\033[38;2;@{rgb.base0C}m"
)

var cancel = errors.New("Cancelled.")

// Show only whole groups. Never pass the characters to the renderer.
func mask(n, width int) string {
	done, active := n/group, n%group
	visible := max(0, (width-8)/(group+2))
	prefix := ""
	if done > visible {
		prefix = "… "
		done = visible
	}
	return gray + prefix + strings.Repeat("●●●●  ", done) +
		orange + strings.Repeat("●", active) + teal + "▏" + reset
}

func erase(s []byte, whole bool) []byte {
	if len(s) == 0 {
		return s
	}
	count := 1
	if whole {
		count = (utf8.RuneCount(s)-1)%group + 1
	}
	for ; count > 0; count-- {
		_, size := utf8.DecodeLastRune(s)
		clear(s[len(s)-size:])
		s = s[:len(s)-size]
	}
	return s
}

func prompt(tty *os.File, title string) ([]byte, error) {
	fd := int(tty.Fd())
	fmt.Fprintf(tty, "\033[?25l\033[?7l%s%s%s\r\n", teal, title, reset)
	defer fmt.Fprint(tty, "\r\033[2K\033[1A\r\033[2K\033[?7h\033[?25h")
	input := bufio.NewReader(tty)
	var secret []byte
	for {
		width, _, err := term.GetSize(fd)
		if err != nil || width < 12 {
			width = 40
		}
		fmt.Fprint(tty, "\r\033[2K", mask(utf8.RuneCount(secret), width))
		r, size, err := input.ReadRune()
		if err != nil {
			clear(secret)
			return nil, cancel
		}
		switch r {
		case 3, 4, 27:
			clear(secret)
			return nil, cancel
		case '\r', '\n':
			if len(secret) > 0 {
				return secret, nil
			}
		case 8, 127:
			secret = erase(secret, false)
		case 23:
			secret = erase(secret, true)
		case 21:
			clear(secret)
			secret = secret[:0]
		default:
			if r >= 32 && !(r == utf8.RuneError && size == 1) {
				secret = utf8.AppendRune(secret, r)
			}
		}
	}
}

func decrypt(data, password []byte) ([]byte, error) {
	id, err := age.NewScryptIdentity(string(password))
	if err != nil {
		return nil, err
	}
	reader, err := age.Decrypt(bytes.NewReader(data), id)
	if err != nil {
		return nil, err
	}
	return io.ReadAll(reader)
}

func verify(plain []byte) bool {
	public, err := os.ReadFile("recipient.txt")
	if err != nil {
		return false
	}
	ids, err := age.ParseIdentities(bytes.NewReader(plain))
	if err != nil || len(ids) != 1 {
		return false
	}
	want := strings.TrimSpace(string(public))
	switch key := ids[0].(type) {
	case *age.X25519Identity:
		return key.Recipient().String() == want
	case *age.HybridIdentity:
		return key.Recipient().String() == want
	default:
		return false
	}
}

func change(tty *os.File, old, plain, current []byte) error {
	for {
		pass, err := prompt(tty, "New passphrase")
		if err != nil {
			return err
		}
		if bytes.Equal(pass, current) {
			clear(pass)
			fmt.Fprint(tty, "Choose a different passphrase.\r\n")
			continue
		}
		recipient, err := age.NewScryptRecipient(string(pass))
		clear(pass)
		if err != nil {
			return err
		}
		var buf bytes.Buffer
		writer, err := age.Encrypt(&buf, recipient)
		if err != nil {
			return err
		}
		if _, err = writer.Write(plain); err != nil {
			return err
		}
		if err = writer.Close(); err != nil {
			return err
		}
		confirm, err := prompt(tty, "Repeat new passphrase")
		if err != nil {
			return err
		}
		check, err := decrypt(buf.Bytes(), confirm)
		clear(confirm)
		valid := err == nil && bytes.Equal(plain, check) && verify(check)
		clear(check)
		if !valid {
			fmt.Fprint(tty, "Verification failed. Original file unchanged. Try again.\r\n")
			continue
		}
		return replace(old, buf.Bytes())
	}
}

// Only ciphertext enters the temporary file, on the same filesystem.
func replace(old, next []byte) error {
	file, err := os.CreateTemp(".", ".identity-*.age")
	if err != nil {
		return err
	}
	defer os.Remove(file.Name())
	defer file.Close()
	if _, err = file.Write(next); err != nil {
		return err
	}
	if err = file.Sync(); err != nil {
		return err
	}
	if err = file.Close(); err != nil {
		return err
	}
	stored, err := os.ReadFile(file.Name())
	if err != nil || !bytes.Equal(stored, next) {
		return errors.New("Write verification failed.")
	}
	previous, err := os.ReadFile(identity)
	if err != nil || !bytes.Equal(previous, old) {
		return errors.New("Identity changed during update.")
	}
	if err = os.Rename(file.Name(), identity); err != nil {
		return err
	}
	dir, err := os.Open(".")
	if err != nil {
		return err
	}
	defer dir.Close()
	return dir.Sync()
}

func run() error {
	if err := unix.Setrlimit(unix.RLIMIT_CORE, &unix.Rlimit{}); err != nil {
		return err
	}
	if err := unix.Prctl(unix.PR_SET_DUMPABLE, 0, 0, 0, 0); err != nil {
		return err
	}
	tty, err := os.OpenFile("/dev/tty", os.O_RDWR, 0)
	if err != nil {
		return err
	}
	defer tty.Close()
	rotate := len(os.Args) == 2 && os.Args[1] == "--change"
	if !rotate {
		output, err := os.Stdout.Stat()
		if len(os.Args) != 1 || err != nil || !output.Mode().IsRegular() || output.Mode().Perm()&0077 != 0 {
			return errors.New("Expected a private runtime file.")
		}
	}
	info, err := os.Lstat(identity)
	if err != nil || !info.Mode().IsRegular() {
		return errors.New("Missing encrypted identity.")
	}
	encrypted, err := os.ReadFile(identity)
	if err != nil {
		return err
	}
	// Keep echo disabled during key derivation and between prompts as well.
	fd := int(tty.Fd())
	state, err := term.MakeRaw(fd)
	if err != nil {
		return err
	}
	defer term.Restore(fd, state)
	title := "Passphrase"
	if rotate {
		title = "Current passphrase"
	}
	fmt.Fprint(tty, "Ctrl+W  Delete group    Ctrl+U  Clear    Ctrl+C  Cancel\r\n")
	for {
		pass, err := prompt(tty, title)
		if err != nil {
			return err
		}
		plain, err := decrypt(encrypted, pass)
		if err != nil {
			clear(pass)
			clear(plain)
			fmt.Fprint(tty, "Could not unlock. Retry or press Ctrl+C.\r\n")
			continue
		}
		defer clear(pass)
		defer clear(plain)
		if !verify(plain) {
			return errors.New("Identity does not match the configured recipient.")
		}
		if rotate {
			return change(tty, encrypted, plain, pass)
		}
		_, err = os.Stdout.Write(plain)
		return err
	}
}

func main() {
	if err := run(); err != nil {
		fmt.Fprintln(os.Stderr, err)
		if errors.Is(err, cancel) {
			os.Exit(130)
		}
		os.Exit(1)
	}
}
