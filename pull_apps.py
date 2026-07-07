#!/usr/bin/env python3
"""
Hope Kiosk - APK Puller
Pulls installed companion app APKs from the connected Android device
and saves them to the apps directory for silent install.
"""
import subprocess
import os
import sys
import json

APPS_DIR = r"build\app\outputs\flutter-apk\apps"
MANIFEST_PATH = os.path.join(APPS_DIR, "apps_manifest.json")
ADB = os.path.join(os.environ.get("LOCALAPPDATA", ""), "Android", "Sdk", "platform-tools", "adb.exe")

# Package name to filename mapping (same as wizard manifestPkgs)
PACKAGES = {
    "com.spotify.music": "spotify.apk",
    "com.duolingo": "duolingo.apk",
    "org.khanacademy.android": "khanacademy.apk",
    "com.google.android.youtube": "youtube.apk",
    "com.sirma.mobile.bible.android": "bible.apk",
    "com.amazon.kindle": "kindle.apk",
    "com.indeed.android.jobsearch": "indeed.apk",
    "com.linkedin.android": "linkedin.apk",
    "com.easybrain.sudoku": "sudoku.apk",
    "com.solitairestudio": "solitaire.apk",
    "com.easybrain.brain": "braintraining.apk",
    "com.google.android.apps.weather": "weather.apk",
    "com.google.android.apps.nbu.files": "files.apk",
}

def run_adb(args):
    cmd = [ADB] + args
    try:
        result = subprocess.run(cmd, capture_output=True, text=True, timeout=30)
        return result.stdout.strip()
    except Exception as e:
        print(f"  ADB error: {e}")
        return ""

def get_apk_path(pkg):
    """Get the installed APK path for a package."""
    output = run_adb(["shell", "pm", "path", pkg])
    if not output or "package:" not in output:
        return None
    path = output.split("package:")[-1].strip()
    return path

def main():
    os.makedirs(APPS_DIR, exist_ok=True)
    
    # Check device
    devices = run_adb(["devices"])
    if "device" not in devices.split("\n")[-2] if len(devices.split("\n")) > 1 else True:
        print("No device connected. Please plug in your phone with USB debugging enabled.")
        sys.exit(1)
    
    print("=" * 60)
    print("Hope Kiosk APK Puller")
    print("=" * 60)
    print(f"Pulling APKs from phone to: {APPS_DIR}")
    print()
    
    pulled = 0
    skipped = 0
    missing = 0
    
    for pkg, filename in PACKAGES.items():
        print(f"Checking: {pkg}...", end=" ")
        
        # Get APK path on device
        apk_path = get_apk_path(pkg)
        if not apk_path:
            print("NOT INSTALLED")
            missing += 1
            continue
        
        # Check if already pulled
        dest = os.path.join(APPS_DIR, filename)
        if os.path.exists(dest):
            size_mb = os.path.getsize(dest) / (1024 * 1024)
            print(f"ALREADY EXISTS ({size_mb:.1f} MB)")
            skipped += 1
            continue
        
        # Pull the APK
        result = run_adb(["pull", apk_path, dest])
        if os.path.exists(dest):
            size_mb = os.path.getsize(dest) / (1024 * 1024)
            print(f"PULLED ({size_mb:.1f} MB)")
            pulled += 1
        else:
            print("FAILED")
            missing += 1
    
    print()
    print("-" * 60)
    print(f"Results: {pulled} pulled, {skipped} already existed, {missing} missing/skipped")
    print(f"Apps directory: {os.path.abspath(APPS_DIR)}")
    
    # List files
    files = os.listdir(APPS_DIR)
    apks = [f for f in files if f.endswith('.apk')]
    if apks:
        print(f"\nAPK files ready for silent install ({len(apks)}):")
        total_size = 0
        for f in sorted(apks):
            size_mb = os.path.getsize(os.path.join(APPS_DIR, f)) / (1024 * 1024)
            total_size += size_mb
            print(f"  {f} ({size_mb:.1f} MB)")
        print(f"  Total: {total_size:.1f} MB")
    
    if missing > 0:
        print(f"\n{missing} apps need to be installed on the phone first via:")
        print("  Hope Kiosk wizard → Step 1 → Download Missing Apps → Play Store")

if __name__ == "__main__":
    main()