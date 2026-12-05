// UULA Toolkit installer for Windows: puts the add-in into PowerPoint and Word (current user, no admin needed).
// It copies the manifest to %LOCALAPPDATA%\UULA Toolkit and registers it under
// HKCU\Software\Microsoft\Office\16.0\WEF\Developer, so PowerPoint and Word load it on their next start.
// Auto-update: it also copies itself to %LOCALAPPDATA%\UULA Toolkit\UULA-Toolkit-Update.exe and runs it with --update
// at login (HKCU Run) and every 6 hours (a scheduled task of the current user). --update downloads the latest
// UULA-Toolkit.xml from the site and replaces the local one only if it is valid and changed (no window, no message).
package main

import (
	"bytes"
	_ "embed"
	"encoding/xml"
	"io"
	"net/http"
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"strings"
	"syscall"
	"time"
	"unsafe"
)

//go:embed UULA-Toolkit.xml
var manifest []byte

const (
	regKey   = `HKCU\Software\Microsoft\Office\16.0\WEF\Developer`
	regValue = "UULA Toolkit"
	title    = "UULA Toolkit"
	mbOK     = 0x00000040 // information icon
	mbErr    = 0x00000010
	mbYesNoC = 0x00000003 | 0x00000020
	idYes    = 6
	idNo     = 7
	runKey   = `HKCU\Software\Microsoft\Windows\CurrentVersion\Run`
	taskName = "UULA Toolkit Update"
	siteURL  = "https://zaheralkablawi.github.io/uula-toolkit/UULA-Toolkit.xml"
	addinID  = "36f5f959-c945-487a-b5d3-c33d6c76f199"
	updExe   = "UULA-Toolkit-Update.exe"
)

var (
	user32     = syscall.NewLazyDLL("user32.dll")
	messageBox = user32.NewProc("MessageBoxW")
)

func box(text string, flags uintptr) int {
	t, _ := syscall.UTF16PtrFromString(text)
	c, _ := syscall.UTF16PtrFromString(title)
	r, _, _ := messageBox.Call(0, uintptr(unsafe.Pointer(t)), uintptr(unsafe.Pointer(c)), flags|0x00100000|0x00040000) // RTL reading + topmost
	return int(r)
}

func reg(args ...string) (string, error) {
	cmd := exec.Command("reg", args...)
	cmd.SysProcAttr = &syscall.SysProcAttr{HideWindow: true}
	out, err := cmd.CombinedOutput()
	return string(out), err
}

func running(exe string) bool {
	cmd := exec.Command("tasklist", "/FI", "IMAGENAME eq "+exe, "/NH")
	cmd.SysProcAttr = &syscall.SysProcAttr{HideWindow: true}
	out, _ := cmd.Output()
	return strings.Contains(strings.ToUpper(string(out)), exe)
}

func run(name string, args ...string) (string, error) {
	cmd := exec.Command(name, args...)
	cmd.SysProcAttr = &syscall.SysProcAttr{HideWindow: true}
	out, err := cmd.CombinedOutput()
	return string(out), err
}

// valid = our add-in id, a complete file, and well-formed XML
func valid(b []byte) bool {
	if !bytes.Contains(b, []byte("<Id>"+addinID+"</Id>")) || !bytes.Contains(b, []byte("</OfficeApp>")) {
		return false
	}
	d := xml.NewDecoder(bytes.NewReader(b))
	for {
		if _, err := d.Token(); err == io.EOF {
			return true
		} else if err != nil {
			return false
		}
	}
}

// update: download the latest install file; replace the local one only if valid and changed. Any failure keeps it.
func update(path string) {
	c := &http.Client{Timeout: 60 * time.Second}
	r, err := c.Get(siteURL + "?t=" + strconv.FormatInt(time.Now().Unix(), 10))
	if err != nil {
		return
	}
	defer r.Body.Close()
	b, err := io.ReadAll(io.LimitReader(r.Body, 2<<20))
	if err != nil || r.StatusCode != 200 || !valid(b) {
		return
	}
	if old, _ := os.ReadFile(path); bytes.Equal(old, b) {
		return
	}
	tmp := path + ".tmp"
	if os.WriteFile(tmp, b, 0o644) == nil {
		os.Rename(tmp, path)
	}
}

func installUpdater(dir string) {
	self, err := os.Executable()
	if err != nil {
		return
	}
	dst := filepath.Join(dir, updExe)
	if !strings.EqualFold(self, dst) {
		if b, err := os.ReadFile(self); err == nil {
			os.WriteFile(dst, b, 0o755)
		}
	}
	cmd := `"` + dst + `" --update`
	reg("add", runKey, "/v", taskName, "/t", "REG_SZ", "/d", cmd, "/f")
	run("schtasks", "/Create", "/F", "/TN", taskName, "/TR", cmd, "/SC", "HOURLY", "/MO", "6")
}

func removeUpdater() {
	reg("delete", runKey, "/v", taskName, "/f")
	run("schtasks", "/Delete", "/F", "/TN", taskName)
}

func main() {
	dir := filepath.Join(os.Getenv("LOCALAPPDATA"), "UULA Toolkit")
	path := filepath.Join(dir, "UULA-Toolkit.xml")
	if len(os.Args) > 1 && os.Args[1] == "--update" {
		update(path)
		return
	}

	if out, err := reg("query", regKey, "/v", regValue); err == nil && strings.Contains(out, regValue) {
		switch box("أداة UULA Toolkit مثبّتة على هذا الجهاز.\n\nنعم = إعادة التثبيت (تحديث)\nلا = إزالة الأداة\n\nUULA Toolkit is already installed.\nYes = reinstall   No = remove", mbYesNoC) {
		case idNo:
			reg("delete", regKey, "/v", regValue, "/f")
			removeUpdater()
			os.RemoveAll(dir)
			box("أُزيلت الأداة. أغلق PowerPoint وWord وافتحهما من جديد.\n\nThe add-in was removed. Restart PowerPoint and Word.", mbOK)
			return
		case idYes:
		default:
			return
		}
	}

	if err := os.MkdirAll(dir, 0o755); err != nil {
		box("تعذّر إنشاء المجلد:\n"+dir+"\n\n"+err.Error(), mbErr)
		return
	}
	if err := os.WriteFile(path, manifest, 0o644); err != nil {
		box("تعذّر نسخ ملف الأداة:\n"+err.Error(), mbErr)
		return
	}
	if out, err := reg("add", regKey, "/v", regValue, "/t", "REG_SZ", "/d", path, "/f"); err != nil {
		box("تعذّر تسجيل الأداة:\n"+out, mbErr)
		return
	}
	installUpdater(dir)
	msg := "تم تثبيت أداة UULA Toolkit ✓\n\n" +
		"1) أغلق PowerPoint وWord تمامًا ثم افتحهما من جديد.\n" +
		"2) ستجد زر UULA Toolkit في تبويب UULA Toolkit في البرنامجين.\n" +
		"   إذا لم يظهر: Insert ← Add-ins ← My Add-ins ← Developer Add-ins.\n\n" +
		"يلزم Microsoft 365 محدّث، وخط UULA Sans مثبّت على الجهاز.\n\n" +
		"UULA Toolkit is installed in PowerPoint and Word. Restart them; the button is on the UULA Toolkit tab."
	if running("POWERPNT.EXE") || running("WINWORD.EXE") {
		msg += "\n\n⚠ PowerPoint أو Word مفتوح الآن: أغلقه وافتحه لتظهر الأداة."
	}
	box(msg, mbOK)
}
