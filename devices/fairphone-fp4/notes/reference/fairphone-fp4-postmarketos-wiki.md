# Fairphone 4 — postmarketOS wiki (reference copy)

Source: postmarketOS wiki page for `fairphone-fp4` (Nura port
notes). Copied 2026-10-06 as mediawiki source. Upstream page
may have moved on; treat this as a snapshot, not the truth.

Status flags that matter for this repo's todos: `audio P`,
`camera P`, `wifi P`, `calls P`, `sms Y`, `mobiledata Y`,
`gps Y`, `accel Y`, `magnet Y`, `light Y`, `proximity Y`,
`haptics Y`, `fingerprint N`, `nfc N`.

---

{{Infobox device
| image = File:Fairphone4-mainline.jpg
| imagecaption = Framebuffer console on mainline kernel

| manufacturer = Fairphone
| name = 4
| codename = fairphone-fp4
| model = FP4
| releaseyear = 2021
| type = handset

| chipset = Qualcomm Snapdragon 750G (SM7225)
| display = 1080×2340 (IPS LCD, 6.3")
| storage = 128/256 GB
| memory = 6/8 GB
| architecture = aarch64

| originalsoftware = Android
| originalversion = 11
| extendedversion = 15
| optionalsoftware = eOS / Ubuntu Touch
| status_fossbootloader = N

| booting = yes
| packaged = yes
| prebuiltimages = yes
| pmoskernel = 7.2
| whet_dhry = 6567.7
| firmwarepackage = {{Firmware package|fairphone-fp4}}

| status_flashing = Y
| status_usbnet = Y
| status_emmc = Y
| status_sdcard = Y
| status_battery = P
| status_screen = Y
| status_touch = Y

| status_3d = Y
| status_audio = P
| status_camera = P
| status_cameraflash = Y

| status_wifi = P
| status_bluetooth = Y
| status_gps = Y
| status_nfc = N

| status_calls = P
| status_sms = Y
| status_mobiledata = Y

| status_fde = Y
| status_otg = Y
| status_hdmidp = N
| status_fingerprint = N

| status_accel = Y
| status_magnet = Y
| status_light = Y
| status_proximity = Y
| status_haptics = Y
}}

== Description ==
Making the fair choice has never been easier. Premium dual cameras with AI scene detection. Long battery life. Clean Android experience. Modular design with eight swappable spare parts. Crafted with fair and recycled focus materials. Five-year warranty and extended support till 2028.

== Boot modes ==
By holding various button combinations while booting, the device can boot into different modes. Unplug from USB, power off the device and press and hold the below buttons to enter the specific boot mode.
{| class="wikitable feature-colors"
! Boot mode
! PWR
! Vol+
! Vol-
|-
| Fastboot
| Y
| N
| Y
|-
| Recovery
| Y
| Y
| N
|-
| Download
| N
| N
| N
|}

You can also enter fastboot as follows: Connect the USB cable to computer. Press and hold Volume Down button. While holding Volume Down button, plug USB cable into the fp4. Phone should boot to fastboot.

== Installation ==
{{note|You should upgrade your phone to the latest official firmware before start tinkering with it. Development is mostly done on the latest firmware.}}

Unlock the bootloader according to the [https://support.fairphone.com/hc/en-us/articles/10492476238865 official instructions]. You do not need to unlock critical partitions.

=== UBports installer ===
You can use [https://devices.ubuntu-touch.io/installer/ UBports Installer] v0.9.8 (or later) to flash a prebuilt image of Nura onto your Fairphone 4. Just select Nura in the OS selection and choose the desired UI and lean back!

=== Web flasher ===
You can use the [https://flash.nura.eco/ Nura web flasher] to flash a prebuilt image of Nura onto your Fairphone 4. Follow the instructions on the page.

=== Manual install ===
*Enter fastboot according to boot modes instructions above.
*Firstly, flash the boot partition: <code>fastboot flash boot *boot.img</code>
*Secondly, you have a few choices to flash the Nura rootfs:
**userdata partition (209GiB usable space): <code>fastboot flash userdata *rootfs.img</code>
**super partition (9GiB usable space): <code>fastboot flash super *rootfs.img</code>
**SD memory card: <code>dd if=*rootfs.img of=/dev/$blk_dev bs=8M status=progress</code>
*Finally, erase the dtbo partition and reboot the device: <code>fastboot erase dtbo reboot</code>

==== SD card notes ====
In case you want to flash to SD card on a different computer, do the following:

1. Edit <code>$(pmbootstrap config aports)/device/community/device-fairphone-fp4/deviceinfo</code> and change the value of <code>deviceinfo_rootfs_image_sector_size</code> to <code>512</code> (the SD card sector size)

2. Run <code>pmbootstrap install --no-sparse</code> (we do not need a sparse image for the SD card)

3. Copy the newly created <code>$(pmbootstrap config work)/chroot_native/home/pmos/rootfs/fairphone-fp4.img</code> to the other computer and flash it there with your preferred flashing tool.

==== Dual booting ====
{{note| Use caution. There was, at least, one [https://forum.fairphone.com/t/stuck-in-fastboot-unlocked/129896 report] of qbootctl corrupting the partition table and bricking the phone.}}

See also [[Dual Booting]] and [[Dual Booting/WiP]] for more info.
* For example, to dual boot with Ubuntu Touch (UT)/Nura (Nura), first ensure [https://support.fairphone.com/hc/en-us/articles/18896094650513-How-to-manually-install-Android-on-your-Fairphone Android is installed], then install UT with [https://devices.ubuntu-touch.io/installer/ ubuntu-installer]. But dual boot can theoretically be done with any operating system that runs on fp4.
* Install latest version of [[installing pmbootstrap|pmbootstrap]] on your computer and run <code>pmbootstrap init</code>.
* Insert your micro SDcard in your computer and follow instructions above for [[#SD_card_notes|SDcards]]. Shutdown phone and insert sdcard.
* Enter Fastboot: Connect the USB cable to computer. Press and hold Volume Down button. While holding Volume Down button, plug USB cable into the fp4. Phone should boot to fastboot.
* Now switch slots: Install the program fastboot to computer. Run <code>fastboot set_active b</code>.
* Erase dtbo on slot B (see above for more details): <code>fastboot erase dtbo</code>.
* Write kernel to slot B: <code>pmbootstrap flasher flash_kernel</code>
* Reboot with <code>pmbootstrap chroot fastboot reboot</code> and Nura should boot.
* To reboot to the other operating system, install as root <code>apk add qbootctl</code> on Nura and run <code>qbootctl -s a</code> and next time you should reboot to the other system.
* If necessary, [[Installation/Using a pre-built image#SD_card_install:_Root_partition_is_too_small|resize your sdcard]].
* Install [https://open-store.io/app/switch-my-slot.shouko Switch My Slot] in UT to boot to Nura (Caution: Hard reboot as soon as you press the button).

=== Return to Android ===
Follow the instructions on the respective official page of [https://support.fairphone.com/hc/en-us/articles/18896094650513 Fairphone-OS] or [https://doc.e.foundation/devices/FP4 Murena-/e/OS] to return to stock Android.

== Partition layout ==
(partition tables omitted from this copy — see upstream page;
layout notes: boot_a/boot_b + recovery_a/recovery_b exist per
slot, 96M each; modem/dsp/bluetooth per slot; userdata 102.8G)

== Components ==
=== Component table ===
{| class="wikitable"
! Component
! Model
! Notes
|-
| Modem
| Snapdragon X52
|
|-
| eSIM
| ST33G1M2-SE
|
|-
| Power button
| PM6350
| pwrkey
|-
| Volume down
| PM6350
| resin
|-
| Volume up
| GPIO
|
|-
| Display
| HX83112A
|
|-
| Touchscreen
| HX83112A
|
|-
| Chipset
| SM7225
|
|-
| GPU
| Adreno 619
|
|-
| SD card
| sdhc_2
|
|-
| Internal storage
| UFS
|
|-
| ToF sensor
| VL53L4(CD?)
|
|-
| Camera flash
| PM6150L
| qcom,leds@d300
|-
| Audio codec
| WCD9380
|
|-
| Amplifier
| AW88264
|
|-
| Earpiece
| BM24-10DS/2
|
|-
| Speaker
| AW88264A
|
|-
| Microphones
| AWC2718M06CX
|
|-
| Vibration motor
| AW8695
|
|-
| WiFi
| WCN3988/WCN3990
|
|-
| Bluetooth
| WCN3988/WCN3990
|
|-
| GNSS/GPS
| AW5015DNR/AW15045FDR
|
|-
| NFC
| ST21NFCD
|
|-
| Fingerprint
|
|
|-
| Sixaxis
| LSM6DSOQTR
|
|-
| Light / Proximity
| TCS37013H
|
|-
| Magnetometer
| AK09918
|
|-
| Fuel gauge
| PM7250B
| qpnp,qg
|-
| Charger
| PM7250B
| qcom,qpnp-smb5
|}

===Audio===
The speakers are working although it may not be available after boot sometimes (that's a bug, please open an issue at pmaports if you find out more details).
The built-in microphones are not working currently.

Speaker audio on the earpiece (left speaker) is distorted.

Uni-directional Bluetooth audio (i.e. A2DP e.g. playing music) works fine while HFP / HSP don't work at all, i.e. there is neither input from a microphone nor output e.g. from a call.

Path:
* CPU via I2S (quinary) to AW88264: speaker (and echo reference back)
* CPU via SoundWire to WCD9380: microphones, etc.

WCD9380 wiring (voice mic MIC1/AMIC1, top mic MIC2/AMIC3, side mic MIC4/AMIC5; HPH/AUX not connected; HAC on EAR) — full table on upstream page.

===Camera===
The focus seems to be locked to 20 cm or so, colours aren't great but adapting to brightness kinda works.
Doesn't work in too dark environments though.

There is no support for piping the image sensor data, along the ToF sensor and IMUs, in the qdsp, no ToF sensor and no actuator support either.
Rear: Sony IMX582 + Giantec GT24P128E + Onsemi LC898219XI, D-PHY.
Front: Sony IMX576 + Giantec GT24P64A, D-PHY.
Wide: Sony IMX582 + Giantec GT24P64A + Dongwoon DW9800W, D-PHY.

=== Wi-Fi ===
Wi-Fi isn't continually usable due to high latency, ping spikes and eventually connection failure.
This issue is tracked in pmaports#2841.

=== GPS ===
Apparently, location works very well in edge.
Just enable it with:
<code>mmcli -m any --location-enable-gps-nmea</code>, go outside and enjoy it with Gnome Maps.

=== Calls ===
It's possible to place and receive calls from cellular network but there will be no audio.
Calls via SIP, for which e.g. GNOME Calls can be used as a client, do work just fine.

=== UART ===
The pins are taken from the Fairphone 4 blueprint for repairers/recyclers:
* RXD = TP1102
* TXD = TP1104
* GND = TP4810

== Contributors ==
* [[User:Z3ntu|Z3ntu]]
