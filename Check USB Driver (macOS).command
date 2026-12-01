#!/usr/bin/env bash
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

echo "================================================================"
echo "  JBL DSP USB Driver (CH340 / CH341) Diagnostic for macOS 27"
echo "================================================================"
echo ""
echo "System Version : $(sw_vers -productName) $(sw_vers -productVersion) ($(sw_vers -buildVersion))"
echo "Architecture   : $(uname -m)"
echo ""

DEXT_PLIST="/System/Library/DriverExtensions/com.apple.DriverKit-AppleUSBCHCOM.dext/Info.plist"
if [[ -f "$DEXT_PLIST" ]]; then
    echo "[OK] Apple built-in CH340/CH341 DriverKit extension is installed:"
    echo "     $DEXT_PLIST"
    /usr/libexec/PlistBuddy -c "Print :IOKitPersonalities" "$DEXT_PLIST" 2>/dev/null | grep -E "idVendor|idProduct|CFBundleIdentifier" || true
else
    echo "[WARN] Built-in AppleUSBCHCOM.dext not found at $DEXT_PLIST"
fi

echo ""
echo "--- Checking third-party WCH extensions (if any) ---"
WCH_EXT="$(systemextensionsctl list 2>/dev/null | grep -i -E "wch|ch34|serial" || true)"
if [[ -n "$WCH_EXT" ]]; then
    echo "$WCH_EXT"
    if echo "$WCH_EXT" | grep -q "waiting for user"; then
        echo "[NOTE] WCH extension is awaiting approval in System Settings -> Privacy & Security."
        echo "       If AppleUSBCHCOM matches below and /dev/cu.usbserial-* exists, the built-in Apple driver works directly."
    fi
else
    echo "No third-party WCH system extensions registered (not needed when AppleUSBCHCOM matches)."
fi

echo ""
echo "--- Connected USB-to-Serial Devices (IOService) ---"
USB_MATCH="$(ioreg -r -c IOUSBHostDevice -l -w 0 2>/dev/null | grep -i -E "USB Serial|USB-SERIAL|CH340|CH341|6790|29987|1a86|7523|55d4|AppleUSBCHCOM|CH34xVCP|IOUserSerial|IOCalloutDevice" || true)"
if [[ -n "$USB_MATCH" ]]; then
    echo "$USB_MATCH"
else
    echo "No CH340/USB-Serial device currently plugged in."
    echo "(Connect your JBL DSP via USB cable and re-run this script.)"
fi

echo ""
echo "--- Active Serial Device Nodes (/dev/cu.*) ---"
ls -la /dev/cu.* 2>/dev/null || echo "No /dev/cu.* nodes found."
echo ""
echo "--- Open Handles on USB Serial Ports (if any) ---"
lsof /dev/cu.*usb* /dev/tty.*usb* 2>/dev/null || echo "No process currently holding a USB serial port."

echo ""
echo "================================================================"
echo "Note: Windows 'usb drive.EXE' installs CH340/CH341 drivers, which"
echo "macOS 27 handles natively via AppleUSBCHCOM.dext."
echo "If macOS prompts in System Settings -> Privacy & Security to allow"
echo "a USB accessory or DriverKit extension, click 'Allow' and replug USB."
echo "================================================================"

if [[ -t 0 ]] && [[ -d "$SCRIPT_DIR/JBL DSP Software.app" ]]; then
    echo ""
    read -r -p "Press [Enter] to launch JBL DSP Software.app (or Ctrl+C to exit)..."
    open "$SCRIPT_DIR/JBL DSP Software.app"
fi
