.PHONY: build dmg
build:
	./build.sh

# Makes Owly.dmg: a disk image with Owly.app and a link to the Applications folder.
dmg: build
	rm -rf .build/dmg Owly.dmg
	mkdir -p .build/dmg
	ditto Owly.app .build/dmg/Owly.app
	ln -s /Applications .build/dmg/Applications
	hdiutil create -volname Owly -srcfolder .build/dmg -format UDZO Owly.dmg
