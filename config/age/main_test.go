package main

import (
	"strings"
	"testing"
)

func TestErase(t *testing.T) {
	for _, tc := range []struct {
		in    string
		whole bool
		want  string
	}{
		{"", true, ""}, {"1234", true, ""}, {"12345", true, "1234"},
		{"12345678", true, "1234"}, {"1234é", false, "1234"}, {"a b 💡!", true, "a b "},
	} {
		if got := string(erase([]byte(tc.in), tc.whole)); got != tc.want {
			t.Fatal(got)
		}
	}
}

func TestMask(t *testing.T) {
	if !strings.Contains(mask(6, 80), gray+"●●●●  "+orange+"●●"+teal) {
		t.Fatal("incorrect colors")
	}
	if !strings.Contains(mask(64, 24), "…") {
		t.Fatal("narrow window")
	}
}
