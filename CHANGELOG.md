# Changelog

## [1.2.0](https://github.com/LorcanChinnock/shot/compare/v1.1.2...v1.2.0) (2026-12-29)


### Features

* **editor:** share by AirDrop, Messages, email and other apps ([#1893](https://github.com/LorcanChinnock/shot/issues/1893)) ([04f05e6](https://github.com/LorcanChinnock/shot/commit/04f05e6c266a2c30db8e607fcbd15f43ba266f00))
* **quick-access:** make a pin's bar small and say how to use the pin again ([#1895](https://github.com/LorcanChinnock/shot/issues/1895)) ([c70300c](https://github.com/LorcanChinnock/shot/commit/c70300ca99bc51f158d3b2eb4880a68f16c74b67)), refs [#1894](https://github.com/LorcanChinnock/shot/issues/1894)
* **quick-access:** make pins easier to move, resize, zoom and fade ([#1888](https://github.com/LorcanChinnock/shot/issues/1888)) ([f7fd355](https://github.com/LorcanChinnock/shot/commit/f7fd3557b0951db8c6cc5b6dd08074ff7032ae33))


### Bug Fixes

* **design:** keep a menu's keys and clicks from the window behind it ([#1899](https://github.com/LorcanChinnock/shot/issues/1899)) ([535a8c9](https://github.com/LorcanChinnock/shot/commit/535a8c9a0b085c611a3df1a5dcbaa29f78ddf37a))
* **design:** read the highlighted menu row to VoiceOver ([#1909](https://github.com/LorcanChinnock/shot/issues/1909)) ([c89a44e](https://github.com/LorcanChinnock/shot/commit/c89a44e0c2f540b44989148f70e9123b38a49da6))
* **quick-access:** remove the drag label from the card ([#1889](https://github.com/LorcanChinnock/shot/issues/1889)) ([422cd97](https://github.com/LorcanChinnock/shot/commit/422cd97f54edac32a8c7a14046975c9d4d8a39ce))
* **updates:** ask about automatic checks after setup, not during it ([#1904](https://github.com/LorcanChinnock/shot/issues/1904)) ([9af0f14](https://github.com/LorcanChinnock/shot/commit/9af0f1443202cbf41501cf55e46bd909982f20aa))

## [1.1.2](https://github.com/LorcanChinnock/shot/compare/v1.1.1...v1.1.2) (2026-12-28)


### Bug Fixes

* **captions:** keep the speech before each pause ([#1870](https://github.com/LorcanChinnock/shot/issues/1870)) ([6bf52dc](https://github.com/LorcanChinnock/shot/commit/6bf52dc8af7242a30f0aeb296333764e20fa504a))
* **permissions:** clear a stale Accessibility grant before asking ([#1855](https://github.com/LorcanChinnock/shot/issues/1855)) ([857d8a9](https://github.com/LorcanChinnock/shot/commit/857d8a98d0483f4d70caa16ff63d6c86c71df793)), refs [#1854](https://github.com/LorcanChinnock/shot/issues/1854)

## [1.1.1](https://github.com/LorcanChinnock/shot/compare/v1.1.0...v1.1.1) (2026-12-28)


### Bug Fixes

* **permissions:** let Screen Recording be allowed after the bundle ID change ([#1869](https://github.com/LorcanChinnock/shot/issues/1869)) ([265985e](https://github.com/LorcanChinnock/shot/commit/265985ec3fb1b0d0c119900c5cf50cc344a3134e))

## [1.1.0](https://github.com/LorcanChinnock/shot/compare/v1.0.2...v1.1.0) (2026-12-28)


### Features

* change the bundle ID to com.lorcanwashere.Shot ([#1858](https://github.com/LorcanChinnock/shot/issues/1858)) ([cd48508](https://github.com/LorcanChinnock/shot/commit/cd48508e903a7cbe1ef19f67ae43d7f0e04dd833))


### Bug Fixes

* **editor:** typed sizes, playhead keys, stuck previews and GIF estimates ([#1864](https://github.com/LorcanChinnock/shot/issues/1864)) ([1369e01](https://github.com/LorcanChinnock/shot/commit/1369e01da91aa5f18fddfffd24c8401563e42bd4))

## [1.0.2](https://github.com/LorcanChinnock/shot/compare/v1.0.1...v1.0.2) (2026-12-27)


### Bug Fixes

* **update:** name the app for Sparkle so an update can change its bundle ID ([#1857](https://github.com/LorcanChinnock/shot/issues/1857)) ([6fe0dea](https://github.com/LorcanChinnock/shot/commit/6fe0dea66197d9705fd658dd02953dc1c564e996))

## [1.0.1](https://github.com/LorcanChinnock/shot/compare/v1.0.0...v1.0.1) (2026-12-25)


### Bug Fixes

* **permissions:** reopen Shot after Quit & Reopen in System Settings ([#1849](https://github.com/LorcanChinnock/shot/issues/1849)) ([b4692ab](https://github.com/LorcanChinnock/shot/commit/b4692ab3136def89e6cf5745a2368df8c272083a)), refs [#1776](https://github.com/LorcanChinnock/shot/issues/1776)
* **video-editor:** keep a voiceover when you save while it's cleaning up ([#1853](https://github.com/LorcanChinnock/shot/issues/1853)) ([2bd8262](https://github.com/LorcanChinnock/shot/commit/2bd8262036ab022d2df4df587ef70c8d12d6a5df))

## [1.0.0](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.112...v1.0.0) (2026-12-23)


### Features

* release 1.0.0 and remove the beta wording ([#1402](https://github.com/LorcanChinnock/shot/issues/1402)) ([4660873](https://github.com/LorcanChinnock/shot/commit/46608730ae46d1b119aad93abd8367411cd6a129))

## [0.7.0-beta.112](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.111...v0.7.0-beta.112) (2026-12-22)


### Bug Fixes

* **capture:** stop the shutter sound from holding up a screenshot ([#1819](https://github.com/LorcanChinnock/shot/issues/1819)) ([59abc61](https://github.com/LorcanChinnock/shot/commit/59abc619600729ac925a6e3773bb219799671cf7))
* **video-editor:** stop video exports getting stuck ([#1824](https://github.com/LorcanChinnock/shot/issues/1824)) ([bf9a962](https://github.com/LorcanChinnock/shot/commit/bf9a962b8c3869395dea04586a5655dab03f156a))

## [0.7.0-beta.111](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.110...v0.7.0-beta.111) (2026-12-21)


### Features

* **release:** ship Shot as a drag-to-Applications disk image ([#1780](https://github.com/LorcanChinnock/shot/issues/1780)) ([1e95572](https://github.com/LorcanChinnock/shot/commit/1e9557239131f342af6df6c659e5bec276cde647))

## [0.7.0-beta.110](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.109...v0.7.0-beta.110) (2026-12-21)


### Features

* **release:** notarize releases with Apple ([#1759](https://github.com/LorcanChinnock/shot/issues/1759)) ([134fa5d](https://github.com/LorcanChinnock/shot/commit/134fa5dc416c918a1c54dc0dd4d00c35277a8ce4))


### Bug Fixes

* ⌘Q closes Shot's windows instead of quitting ([#1771](https://github.com/LorcanChinnock/shot/issues/1771)) ([66c6afb](https://github.com/LorcanChinnock/shot/commit/66c6afb6c9f9daf0af879ba8c44e4a71ae21dc2f))
* **core:** clear two compiler warnings in ShotCore ([#1775](https://github.com/LorcanChinnock/shot/issues/1775)) ([6103135](https://github.com/LorcanChinnock/shot/commit/610313538f33e3caa80ae451121f39061cebfc42))

## [0.7.0-beta.109](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.108...v0.7.0-beta.109) (2026-12-18)


### Features

* **recording:** open recordings straight in the video editor ([#1751](https://github.com/LorcanChinnock/shot/issues/1751)) ([cefb995](https://github.com/LorcanChinnock/shot/commit/cefb995df930199c7d4cfea8ae82c3d07daacfde))


### Bug Fixes

* **capture:** include Shot's own windows in captures ([#1756](https://github.com/LorcanChinnock/shot/issues/1756)) ([6262222](https://github.com/LorcanChinnock/shot/commit/626222248ff35bac62b28af59dd82d76878e0473))
* **editor:** keep the capture animation behind a newly opened editor ([#1753](https://github.com/LorcanChinnock/shot/issues/1753)) ([6222489](https://github.com/LorcanChinnock/shot/commit/6222489de7ce599aa254bb9bdcd88172cf2a6b2a))

## [0.7.0-beta.108](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.107...v0.7.0-beta.108) (2026-12-17)


### Features

* **core:** stickers in the model, drawn by ShotCore ([#1636](https://github.com/LorcanChinnock/shot/issues/1636)) ([3f13207](https://github.com/LorcanChinnock/shot/commit/3f132076a7c2dd1707325982d2d8f708d30b05fb))
* **editor:** add 32 Shot stickers in four sets of 12 ([#1707](https://github.com/LorcanChinnock/shot/issues/1707)) ([9ebdf5d](https://github.com/LorcanChinnock/shot/commit/9ebdf5d66abcaed191175441a734e957a634d2b5))
* **editor:** add a label sticker for your own word ([#1711](https://github.com/LorcanChinnock/shot/issues/1711)) ([6428348](https://github.com/LorcanChinnock/shot/commit/64283486d5654dc92454b0366aa2d0eb5e640ca7))
* **editor:** add the die-cut Edge for stickers and transparent images ([#1645](https://github.com/LorcanChinnock/shot/issues/1645)) ([0040c3c](https://github.com/LorcanChinnock/shot/commit/0040c3c6ff67dd5d4ace24e8c17411fd7e8204c7))
* **editor:** add the Sticker button and picker to the image editor ([#1643](https://github.com/LorcanChinnock/shot/issues/1643)) ([75d3845](https://github.com/LorcanChinnock/shot/commit/75d3845ee5bd12ecc2a8cfdc1eb8ef08defb7541))
* **editor:** change the text on the New and Fixed stickers ([#1698](https://github.com/LorcanChinnock/shot/issues/1698)) ([93aff8f](https://github.com/LorcanChinnock/shot/commit/93aff8f290e71ba47b0f6be7679f7962ec4f5f00))
* **editor:** choose In and Out animations in the video Inspector ([#1706](https://github.com/LorcanChinnock/shot/issues/1706)) ([23658c1](https://github.com/LorcanChinnock/shot/commit/23658c10506c06a8ad9c4d2a526f97a8a520093b)), closes [#1702](https://github.com/LorcanChinnock/shot/issues/1702)
* **editor:** click a note's text to edit it, the rest to select it ([#1649](https://github.com/LorcanChinnock/shot/issues/1649)) ([1c7c07d](https://github.com/LorcanChinnock/shot/commit/1c7c07dd4353bd3da6b5983237058f7c7bf429aa))
* **editor:** drag in and out lengths on the video timeline ([#1708](https://github.com/LorcanChinnock/shot/issues/1708)) ([f7b2dcb](https://github.com/LorcanChinnock/shot/commit/f7b2dcb133f10afba2f10b4737ab90e6fc582a7e)), closes [#1703](https://github.com/LorcanChinnock/shot/issues/1703) [#1683](https://github.com/LorcanChinnock/shot/issues/1683)
* **editor:** give each label sticker its own shape, and fix typing on one ([#1739](https://github.com/LorcanChinnock/shot/issues/1739)) ([5a0e104](https://github.com/LorcanChinnock/shot/commit/5a0e10432acbba45e2e7790a0f546cb4339086a6))
* **editor:** grow the canvas only for a picture's visible pixels, for everyone ([#1694](https://github.com/LorcanChinnock/shot/issues/1694)) ([0fea7d5](https://github.com/LorcanChinnock/shot/commit/0fea7d5f4d05f6546034d8fda2c1e124104143bd))
* **editor:** keep your own GIFs as animated stickers ([#1713](https://github.com/LorcanChinnock/shot/issues/1713)) ([c160306](https://github.com/LorcanChinnock/shot/commit/c160306532b0caaa12d27c6e095b6e8eb1784c31)), closes [#1710](https://github.com/LorcanChinnock/shot/issues/1710) [#1676](https://github.com/LorcanChinnock/shot/issues/1676)
* **editor:** keep your own PDF and SVG stickers vector ([#1704](https://github.com/LorcanChinnock/shot/issues/1704)) ([e1339e8](https://github.com/LorcanChinnock/shot/commit/e1339e8df2ca72828425c4af76cc60cb44a8d6b4))
* **editor:** keep your own pictures as stickers ([#1647](https://github.com/LorcanChinnock/shot/issues/1647)) ([4b2b5da](https://github.com/LorcanChinnock/shot/commit/4b2b5dae5833dfa31085b6e78959691b822eb361))
* **editor:** lift a photo's subject out as a sticker ([#1650](https://github.com/LorcanChinnock/shot/issues/1650)) ([24ee05c](https://github.com/LorcanChinnock/shot/commit/24ee05c5caaed9df81085fcbaa5f2728a0964e8a))
* **editor:** offer the custom colour picker for Shot's stickers ([#1697](https://github.com/LorcanChinnock/shot/issues/1697)) ([2a119a5](https://github.com/LorcanChinnock/shot/commit/2a119a55e8c1f342619fbe02e6edc2c0a425f1bc))
* **editor:** play GIFs added to a video from a file or a drop ([#1712](https://github.com/LorcanChinnock/shot/issues/1712)) ([279eae5](https://github.com/LorcanChinnock/shot/commit/279eae507c444db19f4ec2d085503f8dd9847c6e)), closes [#1709](https://github.com/LorcanChinnock/shot/issues/1709)
* **editor:** redesign the callout as a speech bubble with an optional outline ([#1638](https://github.com/LorcanChinnock/shot/issues/1638)) ([1e39711](https://github.com/LorcanChinnock/shot/commit/1e39711e6a3289f08daf226f090140d0fb209db4))
* **editor:** right-click menus in the image and video editors ([#1743](https://github.com/LorcanChinnock/shot/issues/1743)) ([cc7c151](https://github.com/LorcanChinnock/shot/commit/cc7c15195de5480f801de3d7ec9430aa58394023)), closes [#1741](https://github.com/LorcanChinnock/shot/issues/1741) [#1742](https://github.com/LorcanChinnock/shot/issues/1742)
* **editor:** store and draw in and out animations on video clips ([#1705](https://github.com/LorcanChinnock/shot/issues/1705)) ([f064efe](https://github.com/LorcanChinnock/shot/commit/f064efea2f17eda1d33cff469aa32c4c1f776cac)), closes [#1701](https://github.com/LorcanChinnock/shot/issues/1701)
* **editor:** turn a sticker with a rotate handle ([#1655](https://github.com/LorcanChinnock/shot/issues/1655)) ([f83316d](https://github.com/LorcanChinnock/shot/commit/f83316dc8b5abe38a3574b40424726974ca6ee97))
* **video-editor:** place stickers and emoji over a recording ([#1646](https://github.com/LorcanChinnock/shot/issues/1646)) ([c9f9bf9](https://github.com/LorcanChinnock/shot/commit/c9f9bf92ef0aeb45eca36f193e60240de7012651))
* **video-editor:** turn a sticker with a rotate handle on the canvas ([#1661](https://github.com/LorcanChinnock/shot/issues/1661)) ([a99f19a](https://github.com/LorcanChinnock/shot/commit/a99f19af5d41aac139974924d55f0c80fab2cfe6))


### Bug Fixes

* **editor:** don't animate a blur or pixelate in or out ([#1724](https://github.com/LorcanChinnock/shot/issues/1724)) ([4f2893f](https://github.com/LorcanChinnock/shot/commit/4f2893fee06f5e4d901cd85dee30f0eebe324cca)), closes [#1718](https://github.com/LorcanChinnock/shot/issues/1718)
* **editor:** draw Shot's stickers with their white edge in the Sticker picker ([#1675](https://github.com/LorcanChinnock/shot/issues/1675)) ([39b9793](https://github.com/LorcanChinnock/shot/commit/39b9793d01f5514362c87f822eff7e4c1f7dde77))
* **editor:** edit a label sticker from the keyboard ([#1727](https://github.com/LorcanChinnock/shot/issues/1727)) ([7461ff1](https://github.com/LorcanChinnock/shot/commit/7461ff16e0e27fabbd1a5c2799e3869813bb8a20))
* **editor:** give the sticker and image pickers a solid background ([#1734](https://github.com/LorcanChinnock/shot/issues/1734)) ([3c736dc](https://github.com/LorcanChinnock/shot/commit/3c736dc0455e5d1c35c04455f3346b96fdff9de5))
* **editor:** grow the canvas only for a picture's visible pixels, behind a setting ([#1692](https://github.com/LorcanChinnock/shot/issues/1692)) ([58268f2](https://github.com/LorcanChinnock/shot/commit/58268f219fbac0d0598d320da0bad2d669bb6643))
* **editor:** keep a GIF's place when its clip is split, cut or trimmed ([#1728](https://github.com/LorcanChinnock/shot/issues/1728)) ([e2e1941](https://github.com/LorcanChinnock/shot/commit/e2e19411ee9e0051b0f2437719e5cd5ee1b990e5)), closes [#1720](https://github.com/LorcanChinnock/shot/issues/1720)
* **editor:** keep a sticker's Edge in proportion when it's resized ([#1691](https://github.com/LorcanChinnock/shot/issues/1691)) ([c126e2d](https://github.com/LorcanChinnock/shot/commit/c126e2d1bcdb3811a54006eee7fad0ef7a9058aa))
* **editor:** keep animation handles above the playhead and wedges under names ([#1729](https://github.com/LorcanChinnock/shot/issues/1729)) ([d9493c0](https://github.com/LorcanChinnock/shot/commit/d9493c08fc544a2f2de0403fc9137c2bde231be5)), closes [#1721](https://github.com/LorcanChinnock/shot/issues/1721)
* **editor:** keep the highlighted sticker in view and announced ([#1725](https://github.com/LorcanChinnock/shot/issues/1725)) ([73b4025](https://github.com/LorcanChinnock/shot/commit/73b4025fcb937199dfd6e3368aaadbaeffc63d19))
* **editor:** keep the selection box on the handles, outside a mark's shadow and border ([#1672](https://github.com/LorcanChinnock/shot/issues/1672)) ([b5a657f](https://github.com/LorcanChinnock/shot/commit/b5a657f941c702fb35852df32bec9277ecb36a91))
* **editor:** number your own stickers and send removed ones to the Trash ([#1735](https://github.com/LorcanChinnock/shot/issues/1735)) ([3985615](https://github.com/LorcanChinnock/shot/commit/3985615eba2f7eaff1861fbd06aa4b9271a3039b))
* **editor:** shorten the German label for the Solid border style ([#1733](https://github.com/LorcanChinnock/shot/issues/1733)) ([2cdfd99](https://github.com/LorcanChinnock/shot/commit/2cdfd99773de037c7530e08e87b18b1f88eddadd))
* **editor:** shrink and fade a Pop out over its whole length ([#1726](https://github.com/LorcanChinnock/shot/issues/1726)) ([0429282](https://github.com/LorcanChinnock/shot/commit/042928242708cb4d10e2a29c54887c5cef105393)), closes [#1719](https://github.com/LorcanChinnock/shot/issues/1719)
* **editor:** step a new sticker past one already in the middle of the view ([#1674](https://github.com/LorcanChinnock/shot/issues/1674)) ([a54b1c2](https://github.com/LorcanChinnock/shot/commit/a54b1c2ad1b062991664bc984c42ddac61dc2bce))
* **recording:** keep edits to existing text in the video editor ([cc7c151](https://github.com/LorcanChinnock/shot/commit/cc7c15195de5480f801de3d7ec9430aa58394023))
* stop the crash when drawing monospaced labels ([#1714](https://github.com/LorcanChinnock/shot/issues/1714)) ([6f8f400](https://github.com/LorcanChinnock/shot/commit/6f8f400101ac00ddfa7fc63dc8705f9d75e394c8)), closes [#1639](https://github.com/LorcanChinnock/shot/issues/1639)
* **strings:** translate the sticker and other untranslated strings ([#1665](https://github.com/LorcanChinnock/shot/issues/1665)) ([6f561d2](https://github.com/LorcanChinnock/shot/commit/6f561d296b036380a67ca0e781fc840a35e361ab))
* **video-editor:** place a sticker on a recording with no animation ([#1685](https://github.com/LorcanChinnock/shot/issues/1685)) ([a23b2bf](https://github.com/LorcanChinnock/shot/commit/a23b2bf0ee94b0674c4344812e258c9ab1a73f12))
* **video-editor:** show a placed sticker by moving the playhead past its pop-in ([#1673](https://github.com/LorcanChinnock/shot/issues/1673)) ([02c6bff](https://github.com/LorcanChinnock/shot/commit/02c6bffa60c76336af45d1ffda8adf623d8c3df7))

## [0.7.0-beta.107](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.106...v0.7.0-beta.107) (2026-12-14)


### Features

* **capture:** match the snap and highlight to the captured shape ([#1628](https://github.com/LorcanChinnock/shot/issues/1628)) ([3145765](https://github.com/LorcanChinnock/shot/commit/3145765400d8bbb127301341b434a8695347270c)), closes [#1627](https://github.com/LorcanChinnock/shot/issues/1627)

## [0.7.0-beta.106](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.105...v0.7.0-beta.106) (2026-12-14)


### Bug Fixes

* **about:** credit Lorcan without the surname ([#1625](https://github.com/LorcanChinnock/shot/issues/1625)) ([acec733](https://github.com/LorcanChinnock/shot/commit/acec733ae551fcfdd6b79ff15019db75302fc188))
* **settings:** open the website at its new address ([#1622](https://github.com/LorcanChinnock/shot/issues/1622)) ([70ea56a](https://github.com/LorcanChinnock/shot/commit/70ea56a3bb4c990d2fa11cce06e8869cc776c243)), closes [#1620](https://github.com/LorcanChinnock/shot/issues/1620)

## [0.7.0-beta.105](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.104...v0.7.0-beta.105) (2026-12-14)


### Features

* **recording:** show and place the camera picture from the record bar ([#1618](https://github.com/LorcanChinnock/shot/issues/1618)) ([8128309](https://github.com/LorcanChinnock/shot/commit/81283097076c639664690a67a4c228ff8dfe8f2b))

## [0.7.0-beta.104](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.103...v0.7.0-beta.104) (2026-12-14)


### Features

* **capture:** show microphone and camera switches on the capture bar ([#1544](https://github.com/LorcanChinnock/shot/issues/1544)) ([cb4a228](https://github.com/LorcanChinnock/shot/commit/cb4a228bc6e84239a1db14ff15bcb2067539a4ab))
* **editor:** a Callout tool that points at something ([#1614](https://github.com/LorcanChinnock/shot/issues/1614)) ([a155361](https://github.com/LorcanChinnock/shot/commit/a155361f911005c2c2d40b42f5ae1e9d6483ec55))
* **editor:** highlighter and paper colours in the style bar ([#1611](https://github.com/LorcanChinnock/shot/issues/1611)) ([07122ff](https://github.com/LorcanChinnock/shot/commit/07122ffbc378621d6bf57f44e41eea943db58b1d))
* **editor:** one colour and Outline or Filled for shapes ([#1613](https://github.com/LorcanChinnock/shot/issues/1613)) ([6e8830d](https://github.com/LorcanChinnock/shot/commit/6e8830dfcfc23275818d665ebb12971e01a84aa0))
* **editor:** one size control and named switches in the style bar ([#1608](https://github.com/LorcanChinnock/shot/issues/1608)) ([ecc5fca](https://github.com/LorcanChinnock/shot/commit/ecc5fca5b47383840e4e38e1aac2271b0d0aae9d))
* **editor:** store a callout's pointer tip and draw it in ShotCore ([#1565](https://github.com/LorcanChinnock/shot/issues/1565)) ([c13affb](https://github.com/LorcanChinnock/shot/commit/c13affb7ddb28afaf91dc1beeca4901f75783386))
* **video-editor:** change the speed of part of a recording ([#1552](https://github.com/LorcanChinnock/shot/issues/1552)) ([751dc16](https://github.com/LorcanChinnock/shot/commit/751dc167df164c4dd0d4f4cde34da11acb3b78d1))
* **video-editor:** clean up background noise in voiceovers ([#1551](https://github.com/LorcanChinnock/shot/issues/1551)) ([2695958](https://github.com/LorcanChinnock/shot/commit/26959582d4f8c7a87d768759d3f1b013789cf215))
* **video-editor:** clear out voiceover takes nothing uses any more ([#1545](https://github.com/LorcanChinnock/shot/issues/1545)) ([9c4d6ea](https://github.com/LorcanChinnock/shot/commit/9c4d6ead8c5c60e6fa45a28211ae2b5c3d0c8a8c))
* **video-editor:** cut long pauses out of speech ([#1549](https://github.com/LorcanChinnock/shot/issues/1549)) ([52ec1ec](https://github.com/LorcanChinnock/shot/commit/52ec1ec2902d7e4b4655019c0ee26ad6396a3d72))
* **video-editor:** let Trim idle work after any edit ([#1546](https://github.com/LorcanChinnock/shot/issues/1546)) ([1f954ef](https://github.com/LorcanChinnock/shot/commit/1f954ef5bdf33a8c65e334ef5f898e07b455c6bb))
* **video-editor:** lower the video's sound while a voiceover plays ([#1547](https://github.com/LorcanChinnock/shot/issues/1547)) ([7175df3](https://github.com/LorcanChinnock/shot/commit/7175df3854f696555ea7defb1f58e16cf0d9d5bf))
* **video-editor:** make captions from speech, on your Mac ([#1550](https://github.com/LorcanChinnock/shot/issues/1550)) ([0958915](https://github.com/LorcanChinnock/shot/commit/0958915d6555240209f83a0fc489208b1ecfee35))
* **video-editor:** record a voiceover while editing a recording ([#1542](https://github.com/LorcanChinnock/shot/issues/1542)) ([7b63fc7](https://github.com/LorcanChinnock/shot/commit/7b63fc71a24387630c0558dec78f490ad2100815))
* **video-editor:** zoom in on clicks ([#1548](https://github.com/LorcanChinnock/shot/issues/1548)) ([a7ded8a](https://github.com/LorcanChinnock/shot/commit/a7ded8adafb54654a3bd709ecb1c3a2cba702161))


### Bug Fixes

* **a11y:** make the keyboard focus ring visible in light mode ([#1603](https://github.com/LorcanChinnock/shot/issues/1603)) ([19acbe1](https://github.com/LorcanChinnock/shot/commit/19acbe1fc42cfe8ab26258ca84160fd878bc2dcb))
* **captions:** say clearly that audio isn't sent to Apple ([#1602](https://github.com/LorcanChinnock/shot/issues/1602)) ([6451a1d](https://github.com/LorcanChinnock/shot/commit/6451a1d571dc0a6daeaff569223537ad90b13a5f))
* **capture:** skip see-through windows when picking a window ([#1598](https://github.com/LorcanChinnock/shot/issues/1598)) ([f653a8c](https://github.com/LorcanChinnock/shot/commit/f653a8c6b7274061d1781d262b82c442d0a3609d))
* **editor:** fit the title bar in every language at the smallest width ([#1601](https://github.com/LorcanChinnock/shot/issues/1601)) ([901905b](https://github.com/LorcanChinnock/shot/commit/901905b67eef8d8aed13ba1f833e55981be9915e))
* **editor:** keep a note's text colour to that note ([#1604](https://github.com/LorcanChinnock/shot/issues/1604)) ([3b60f52](https://github.com/LorcanChinnock/shot/commit/3b60f52f56dee0c0ba2f96f7e4193200eb17de50))
* **gallery:** give the keyboard back to captures after the tag list ([#1612](https://github.com/LorcanChinnock/shot/issues/1612)) ([2cb597f](https://github.com/LorcanChinnock/shot/commit/2cb597f5fabd093f0da3ae77b96bb8a959ba0103))
* **gallery:** keep VoiceOver on the selected capture when keys come quickly ([#1615](https://github.com/LorcanChinnock/shot/issues/1615)) ([1ff325e](https://github.com/LorcanChinnock/shot/commit/1ff325eacbac3ba4fdf310b1dc86fe15f7a2c6e3)), closes [#1605](https://github.com/LorcanChinnock/shot/issues/1605)
* **settings:** confirm Reset and Clear in a sheet ([#1600](https://github.com/LorcanChinnock/shot/issues/1600)) ([0ae8b6b](https://github.com/LorcanChinnock/shot/commit/0ae8b6b71f9d481da58f5ab1e16223ba636213bd))
* **text:** read text and reset Screen Recording off the main actor and the Swift pool ([#1528](https://github.com/LorcanChinnock/shot/issues/1528)) ([9377ef5](https://github.com/LorcanChinnock/shot/commit/9377ef5bf497a80f8a5dc8ca1ba6d2d031b3c672))
* **video-editor:** make cuts, Trim idle, pauses and speed treat every lane the same way ([#1560](https://github.com/LorcanChinnock/shot/issues/1560)) ([13d15a6](https://github.com/LorcanChinnock/shot/commit/13d15a64eb263af5d093626fd74218917776c610))
* wait on real signals instead of guessed delays ([#1529](https://github.com/LorcanChinnock/shot/issues/1529)) ([ddd135c](https://github.com/LorcanChinnock/shot/commit/ddd135c3560db46a7b5d5ceba07a55b33f40b56c))
* **welcome:** highlight Relaunch after you open System Settings ([#1592](https://github.com/LorcanChinnock/shot/issues/1592)) ([05df236](https://github.com/LorcanChinnock/shot/commit/05df236ab640bd1bb50145ea8134ac3c4176ceeb))
* **windows:** show the title bar's controls in full screen ([#1599](https://github.com/LorcanChinnock/shot/issues/1599)) ([b10fe7e](https://github.com/LorcanChinnock/shot/commit/b10fe7e3c57ad5172d98d99290d4ae6f4de7bd00))

## [0.7.0-beta.103](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.102...v0.7.0-beta.103) (2026-11-29)


### Features

* **video-editor:** drop the duplicate export toast and add Show in Finder ([#1513](https://github.com/LorcanChinnock/shot/issues/1513)) ([f57f6c4](https://github.com/LorcanChinnock/shot/commit/f57f6c41dc62dd64d5364467e60e168d1b8713d4))


### Bug Fixes

* **video-editor:** survive frames that won't decode and show progress for every export ([#1510](https://github.com/LorcanChinnock/shot/issues/1510)) ([a33ab05](https://github.com/LorcanChinnock/shot/commit/a33ab053d1cf2775fa7c4397449da3e6388b26f6))

## [0.7.0-beta.102](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.101...v0.7.0-beta.102) (2026-11-25)


### Features

* **menu-bar:** add a setting to hide Shot's menu bar icon ([#1507](https://github.com/LorcanChinnock/shot/issues/1507)) ([751274e](https://github.com/LorcanChinnock/shot/commit/751274e12ccbd06275cb5d42ecc8c3f3c9b08ba4))

## [0.7.0-beta.101](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.100...v0.7.0-beta.101) (2026-11-24)


### Bug Fixes

* **capture:** keep the loupe and guides off the whole capture bar ([#1498](https://github.com/LorcanChinnock/shot/issues/1498)) ([47d8797](https://github.com/LorcanChinnock/shot/commit/47d8797b4957073595a44af771e493ad7af1e7a3))

## [0.7.0-beta.100](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.99...v0.7.0-beta.100) (2026-11-24)


### Bug Fixes

* **capture:** make the whole capture bar one click target ([#1495](https://github.com/LorcanChinnock/shot/issues/1495)) ([6479b9e](https://github.com/LorcanChinnock/shot/commit/6479b9eb7bcb79a330dd4124273612986389e95e))

## [0.7.0-beta.99](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.98...v0.7.0-beta.99) (2026-11-21)


### Features

* **editor:** make the style bar's Glow a glyph button ([#1488](https://github.com/LorcanChinnock/shot/issues/1488)) ([1a53ea8](https://github.com/LorcanChinnock/shot/commit/1a53ea84ae2a5dd625c89bb0cc7c4253f5aedae5))

## [0.7.0-beta.98](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.97...v0.7.0-beta.98) (2026-11-20)


### Features

* **window:** make one Shot window the only window ([#1483](https://github.com/LorcanChinnock/shot/issues/1483)) ([48e6c44](https://github.com/LorcanChinnock/shot/commit/48e6c44e9d9d93d060b542db0f2065833ac19e3c))

## [0.7.0-beta.97](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.96...v0.7.0-beta.97) (2026-11-20)


### Features

* **capture:** add a Window shadow toggle to the capture bar, off by default ([#1451](https://github.com/LorcanChinnock/shot/issues/1451)) ([b86da78](https://github.com/LorcanChinnock/shot/commit/b86da782aa1e61431af0aa7aa202237955ae3026))
* **capture:** switch between screenshot and recording from the capture bar ([#1453](https://github.com/LorcanChinnock/shot/issues/1453)) ([ca59c85](https://github.com/LorcanChinnock/shot/commit/ca59c857448c53e66cb43323c7305fececfdb992))
* **editor:** drag a layer from anywhere on its row ([#1462](https://github.com/LorcanChinnock/shot/issues/1462)) ([efda432](https://github.com/LorcanChinnock/shot/commit/efda4326ac1f3485f3fdd007fe32095c2fe62eee))
* find large captures and duplicates in Make room, pinch to resize the gallery, and tidy the capture bar ([#1479](https://github.com/LorcanChinnock/shot/issues/1479)) ([fb80189](https://github.com/LorcanChinnock/shot/commit/fb80189cdc87b2e6483152937fdd3d325bd88049))
* **welcome:** draw Try it as the area picker and line up the Shortcuts picture ([#1452](https://github.com/LorcanChinnock/shot/issues/1452)) ([e1b0e5f](https://github.com/LorcanChinnock/shot/commit/e1b0e5f59be66a974d68f98f97b0e94598b75f43))
* **window:** add Take a screenshot to the empty library and hide the sidebar when narrow ([#1470](https://github.com/LorcanChinnock/shot/issues/1470)) ([985c263](https://github.com/LorcanChinnock/shot/commit/985c263f31e8f80e6ecb1a806e27f7b8eda403ad))
* **window:** give the one window's sidebars a quiet style ([#1468](https://github.com/LorcanChinnock/shot/issues/1468)) ([20667fd](https://github.com/LorcanChinnock/shot/commit/20667fd6b91cc7ea4334fbf24e92390d51e72d4d))
* **window:** search settings and captures from one field ([#1469](https://github.com/LorcanChinnock/shot/issues/1469)) ([b1b6980](https://github.com/LorcanChinnock/shot/commit/b1b698096257b8bc42bc1ac5b7a2fa9815f73767))
* **window:** show the library and Settings in one window behind a hidden switch ([#1467](https://github.com/LorcanChinnock/shot/issues/1467)) ([c538121](https://github.com/LorcanChinnock/shot/commit/c538121c232d8ce5e6bebfaa6019e0f3c90b65dc))


### Bug Fixes

* **capture:** switch between screenshot and recording by clicking the kind's name ([#1473](https://github.com/LorcanChinnock/shot/issues/1473)) ([8238329](https://github.com/LorcanChinnock/shot/commit/8238329b4112e6936534dab01d873bff78872d5d))
* **updates:** open the update window on top of other windows ([#1444](https://github.com/LorcanChinnock/shot/issues/1444)) ([f0860a7](https://github.com/LorcanChinnock/shot/commit/f0860a714bb0424b5f32d10d5bd70f5ab80659fd))
* write the screenshot shortcuts as ⇧⌘, the order macOS uses ([#1450](https://github.com/LorcanChinnock/shot/issues/1450)) ([1613a4e](https://github.com/LorcanChinnock/shot/commit/1613a4e54c34e1439f44f766f4d1c825928b5248))

## [0.7.0-beta.96](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.95...v0.7.0-beta.96) (2026-11-19)


### Features

* **editor:** add a glow toggle for arrows, lines and shapes ([#1442](https://github.com/LorcanChinnock/shot/issues/1442)) ([78b258d](https://github.com/LorcanChinnock/shot/commit/78b258dfa7abb1ac8d70306e3c2b5cec64e164b9))
* **editor:** show recent custom colours in the colour picker ([#1429](https://github.com/LorcanChinnock/shot/issues/1429)) ([95e8e03](https://github.com/LorcanChinnock/shot/commit/95e8e03d9352071faca96e905f5a446395139335))
* **gallery:** pop new captures in and slide tiles together after a delete ([#1436](https://github.com/LorcanChinnock/shot/issues/1436)) ([0fc283f](https://github.com/LorcanChinnock/shot/commit/0fc283f38b8b2ce4e9a496926483f5093e5c5af6))
* **quick-access:** deal the stack out and drop it back with staggered springs ([#1431](https://github.com/LorcanChinnock/shot/issues/1431)) ([938f824](https://github.com/LorcanChinnock/shot/commit/938f8243e87ca068a2eda14a3c5f9b17d6426e71))
* **quick-access:** grow pins out of their card and lift cards as they're dragged out ([#1438](https://github.com/LorcanChinnock/shot/issues/1438)) ([099ff12](https://github.com/LorcanChinnock/shot/commit/099ff127adf00d61b8a07a096275937ebbd9a68c))
* slide the selected tool and capture mode ink between choices ([#1440](https://github.com/LorcanChinnock/shot/issues/1440)) ([4556608](https://github.com/LorcanChinnock/shot/commit/4556608b822e885b88e1c6f56e0ad8a9ac00e9a4))


### Bug Fixes

* clear Quick Access "Copied" on hover and close the colour picker on release ([#1425](https://github.com/LorcanChinnock/shot/issues/1425)) ([bee1476](https://github.com/LorcanChinnock/shot/commit/bee1476e4e70d7ff6e5ed1098500ca7b41c2ddab))
* **editor:** drag spotlights and blurs after drawing them ([#1427](https://github.com/LorcanChinnock/shot/issues/1427)) ([2714d3e](https://github.com/LorcanChinnock/shot/commit/2714d3ed273f93ed897fed55a34cf51409407da7))

## [0.7.0-beta.95](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.94...v0.7.0-beta.95) (2026-11-19)


### Features

* **editor:** picking a layer takes up its tool ([#1421](https://github.com/LorcanChinnock/shot/issues/1421)) ([e00c6ea](https://github.com/LorcanChinnock/shot/commit/e00c6ea20ff401f054e57be000c77de7a3246ce5))

## [0.7.0-beta.94](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.93...v0.7.0-beta.94) (2026-11-18)


### Features

* confirm copies on the Quick Access card and editor buttons ([#1419](https://github.com/LorcanChinnock/shot/issues/1419)) ([4a62841](https://github.com/LorcanChinnock/shot/commit/4a62841cee534bccebd0317f0c284b6554c13380))


### Bug Fixes

* **editor:** show transparent rounded corners as transparent ([#1416](https://github.com/LorcanChinnock/shot/issues/1416)) ([84c41b3](https://github.com/LorcanChinnock/shot/commit/84c41b37a794c571b1f8bb1e23afec0b90b83e11))

## [0.7.0-beta.93](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.92...v0.7.0-beta.93) (2026-11-17)


### Bug Fixes

* **quick-access:** call Pin "Pin to Screen" everywhere ([#1406](https://github.com/LorcanChinnock/shot/issues/1406)) ([e757a1c](https://github.com/LorcanChinnock/shot/commit/e757a1c10785acb9a93c1f4f4b395328a230098b)), closes [#1405](https://github.com/LorcanChinnock/shot/issues/1405)
* **settings:** find the microphone picker when searching for "microphone" ([#1403](https://github.com/LorcanChinnock/shot/issues/1403)) ([d05785c](https://github.com/LorcanChinnock/shot/commit/d05785c11b98a7b7eba0605bb8cc1c154ed0952d)), closes [#1376](https://github.com/LorcanChinnock/shot/issues/1376)

## [0.7.0-beta.92](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.91...v0.7.0-beta.92) (2026-11-16)


### Bug Fixes

* **update:** let the update window be dragged ([#1399](https://github.com/LorcanChinnock/shot/issues/1399)) ([a6fbf45](https://github.com/LorcanChinnock/shot/commit/a6fbf45062dd2fa4e5a3809e1240a9418816c127)), closes [#1398](https://github.com/LorcanChinnock/shot/issues/1398)

## [0.7.0-beta.91](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.90...v0.7.0-beta.91) (2026-11-16)


### Bug Fixes

* **capture:** bring the capture bar back when the pointer moves onto it after it fades ([#1386](https://github.com/LorcanChinnock/shot/issues/1386)) ([b3008ad](https://github.com/LorcanChinnock/shot/commit/b3008adc1bbe3c62929bfb400206d3032a7d9f7b))
* **editor:** crop a window capture to the window when the crop cuts into it ([#1389](https://github.com/LorcanChinnock/shot/issues/1389)) ([965689a](https://github.com/LorcanChinnock/shot/commit/965689a2e9286985ab58e911abf7faa04bfc831f))
* **editor:** keep the fitted image clear of the style bar ([#1388](https://github.com/LorcanChinnock/shot/issues/1388)) ([a34f079](https://github.com/LorcanChinnock/shot/commit/a34f0790a0da6d3ef2678a14ceeb4942e7b7950b))
* **editor:** say "Your edits are lost" when closing with unsaved changes ([#1394](https://github.com/LorcanChinnock/shot/issues/1394)) ([beb7b24](https://github.com/LorcanChinnock/shot/commit/beb7b24f2cedb5237fc7d75fe6cab33b5873819a)), closes [#1380](https://github.com/LorcanChinnock/shot/issues/1380)
* **gallery:** cut long capture names from the front so the time stays visible ([#1391](https://github.com/LorcanChinnock/shot/issues/1391)) ([5f23ec5](https://github.com/LorcanChinnock/shot/commit/5f23ec5e50d062a5bcc6259428a64481230f0774)), closes [#1373](https://github.com/LorcanChinnock/shot/issues/1373)
* **gallery:** let the toolbar's search field, Sort menu and size slider take clicks ([#1383](https://github.com/LorcanChinnock/shot/issues/1383)) ([6821183](https://github.com/LorcanChinnock/shot/commit/682118377b8458ebbb60ec125097ec3d09a4f12d))
* **gallery:** say "1 capture" in the sidebar's VoiceOver value ([#1393](https://github.com/LorcanChinnock/shot/issues/1393)) ([d9e4c70](https://github.com/LorcanChinnock/shot/commit/d9e4c707a09ed6caf08e9f8267c79de5e04fdf5b)), closes [#1378](https://github.com/LorcanChinnock/shot/issues/1378)
* **gallery:** show how many captures match while searching ([#1395](https://github.com/LorcanChinnock/shot/issues/1395)) ([db7c2f0](https://github.com/LorcanChinnock/shot/commit/db7c2f05bb3371db68d0af5a004d56758dd730a8)), closes [#1379](https://github.com/LorcanChinnock/shot/issues/1379)
* **gallery:** show wide captures whole in thumbnails instead of a blank middle ([#1387](https://github.com/LorcanChinnock/shot/issues/1387)) ([3ccca3a](https://github.com/LorcanChinnock/shot/commit/3ccca3ae0142c9287bf71f25c2e35d820c16fb42))
* **quick-access:** keep the pin bar's opacity label in place as the opacity changes ([#1390](https://github.com/LorcanChinnock/shot/issues/1390)) ([6e418f0](https://github.com/LorcanChinnock/shot/commit/6e418f02ae0ffd591e743cdbaa6091b6c2a1c862)), closes [#1371](https://github.com/LorcanChinnock/shot/issues/1371)
* **video-editor:** say the original recording is in the Trash after Save ([#1384](https://github.com/LorcanChinnock/shot/issues/1384)) ([182655b](https://github.com/LorcanChinnock/shot/commit/182655be175df15924d858a8cc20426239d798e0))
* **video-editor:** say Trim idle found no movement or speech instead of "nothing to keep" ([#1392](https://github.com/LorcanChinnock/shot/issues/1392)) ([9c41a29](https://github.com/LorcanChinnock/shot/commit/9c41a29e20dbdfa863e084af0acf84228beac88e)), closes [#1374](https://github.com/LorcanChinnock/shot/issues/1374)

## [0.7.0-beta.90](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.89...v0.7.0-beta.90) (2026-11-16)


### Features

* **gallery:** Rename, Pin and Export GIF in the selection bar's More menu ([#1353](https://github.com/LorcanChinnock/shot/issues/1353)) ([1ca9f21](https://github.com/LorcanChinnock/shot/commit/1ca9f218b7de73c3afe549d639880b57ee4385d0))
* **recording:** mute, camera and discard rows in the menu bar while recording ([#1327](https://github.com/LorcanChinnock/shot/issues/1327)) ([e04ada8](https://github.com/LorcanChinnock/shot/commit/e04ada883cc34ef7aeb673de86876de6938f3050))
* **video-editor:** select clips, lanes and ranges on the timeline from the keyboard ([#1338](https://github.com/LorcanChinnock/shot/issues/1338)) ([a4e7f13](https://github.com/LorcanChinnock/shot/commit/a4e7f13fe0bb35ca0fa04cbdef806426cc4c9cca))


### Bug Fixes

* **app:** give plain-styled buttons the accent focus halo ([#1352](https://github.com/LorcanChinnock/shot/issues/1352)) ([8012608](https://github.com/LorcanChinnock/shot/commit/80126087016e6d10f52535608d5b9d6f1513f0c1))
* **app:** keep toasts with a button up for 5 seconds and hold them for VoiceOver ([#1328](https://github.com/LorcanChinnock/shot/issues/1328)) ([446d9e0](https://github.com/LorcanChinnock/shot/commit/446d9e0ae77880dfbebc3c6f0f89339d1a270e67))
* **app:** leave Space and the arrow keys to a focused control ([#1322](https://github.com/LorcanChinnock/shot/issues/1322)) ([b85cbab](https://github.com/LorcanChinnock/shot/commit/b85cbabc9ae7600bf273408781b61ea6ec9b4fd2))
* **app:** read the highlighted row of Shot's drop-down menus to VoiceOver ([#1355](https://github.com/LorcanChinnock/shot/issues/1355)) ([d37e143](https://github.com/LorcanChinnock/shot/commit/d37e143be672b6d6991dac7091b8ea4e206d419e))
* **editor:** move and resize the crop from the keyboard and VoiceOver ([#1344](https://github.com/LorcanChinnock/shot/issues/1344)) ([7bff789](https://github.com/LorcanChinnock/shot/commit/7bff789a6bba1ffc241a0fe7f68f84b6530d676a))
* **editor:** scroll a zoomed picture clear of the zoom control ([#1318](https://github.com/LorcanChinnock/shot/issues/1318)) ([e78479b](https://github.com/LorcanChinnock/shot/commit/e78479b5c5fb05e17df76afe6b0de04b6ec73e5d))
* **gallery:** move VoiceOver to the capture the arrow keys select ([#1354](https://github.com/LorcanChinnock/shot/issues/1354)) ([e170e85](https://github.com/LorcanChinnock/shot/commit/e170e85530a9e3804ea9ee3a1779d61b3e42ea74))
* **quick-access:** announce new cards and hold them while VoiceOver is on one ([#1329](https://github.com/LorcanChinnock/shot/issues/1329)) ([b36dbfd](https://github.com/LorcanChinnock/shot/commit/b36dbfdbbb90d657c9dc41bcaf7f358122a23fcb))
* **recording:** move and resize the frame from the keyboard before recording ([#1345](https://github.com/LorcanChinnock/shot/issues/1345)) ([8ad1c34](https://github.com/LorcanChinnock/shot/commit/8ad1c34ccae591ea7b155d416b4f0ccfe9948efd))
* **recording:** move the camera bubble from the keyboard and VoiceOver ([#1347](https://github.com/LorcanChinnock/shot/issues/1347)) ([0ad5f0a](https://github.com/LorcanChinnock/shot/commit/0ad5f0ac94f1f78aefcd88c0e8b505bd11e5d48b))
* **recording:** show the microphone Shot will actually record, and keep the pickers current ([#1363](https://github.com/LorcanChinnock/shot/issues/1363)) ([5e96383](https://github.com/LorcanChinnock/shot/commit/5e96383f19f76e69da674987d442a3ff8db4c62f))
* **settings:** suggest restarting the Mac when Open Shot at login can't change ([#1320](https://github.com/LorcanChinnock/shot/issues/1320)) ([d9e99ae](https://github.com/LorcanChinnock/shot/commit/d9e99ae65938bf999b503b75c5035411346987c3)), closes [#1319](https://github.com/LorcanChinnock/shot/issues/1319)
* **video-editor:** list annotations over the video to VoiceOver ([#1337](https://github.com/LorcanChinnock/shot/issues/1337)) ([cf0d704](https://github.com/LorcanChinnock/shot/commit/cf0d70402cf462a74f5185a79c048cf4d53bb209))
* **video-editor:** move and resize the crop from the keyboard and VoiceOver ([#1346](https://github.com/LorcanChinnock/shot/issues/1346)) ([b600343](https://github.com/LorcanChinnock/shot/commit/b6003430210db48fd23edf7ea96314b814205f38))
* **video-editor:** reach the lane switches and lane menu by keyboard and VoiceOver ([#1336](https://github.com/LorcanChinnock/shot/issues/1336)) ([a5e27c7](https://github.com/LorcanChinnock/shot/commit/a5e27c7bd06ab1c062bb8e63cee9b40f0e760407))
* **video-editor:** read the timeline zoom slider's level to VoiceOver ([#1335](https://github.com/LorcanChinnock/shot/issues/1335)) ([96c9156](https://github.com/LorcanChinnock/shot/commit/96c9156007472103e59c23ba1a1a13f9585c3b83))
* **video-editor:** show the timeline's clips, keyframes and cuts to VoiceOver ([#1339](https://github.com/LorcanChinnock/shot/issues/1339)) ([7330909](https://github.com/LorcanChinnock/shot/commit/73309098745e23f16801922fe37888d1174176cf))

## [0.7.0-beta.89](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.88...v0.7.0-beta.89) (2026-11-13)


### Features

* **editor:** choose rectangle or ellipse from the style bar ([#1300](https://github.com/LorcanChinnock/shot/issues/1300)) ([4424c9b](https://github.com/LorcanChinnock/shot/commit/4424c9b3e85d7056a02b4dca1f6bdea5052babda))
* **editor:** drag out a text box that wraps, and type at once ([#1301](https://github.com/LorcanChinnock/shot/issues/1301)) ([f59f354](https://github.com/LorcanChinnock/shot/commit/f59f354c1fd605451f2388b5d2e5d3e25e473231))
* **editor:** every style option in the bar, slide-app text boxes and ⌘Z that always undoes ([#1315](https://github.com/LorcanChinnock/shot/issues/1315)) ([5a4fb81](https://github.com/LorcanChinnock/shot/commit/5a4fb816b437aa9f56e4a833b5c500ae3948f582))
* **editor:** smooth the pen's strokes when you let go ([#1310](https://github.com/LorcanChinnock/shot/issues/1310)) ([f181ddf](https://github.com/LorcanChinnock/shot/commit/f181ddf0e7c7b7505943b169a91a021735c445fd))


### Bug Fixes

* **app:** a Dock click brings back the open window instead of Settings ([#1317](https://github.com/LorcanChinnock/shot/issues/1317)) ([7128cc9](https://github.com/LorcanChinnock/shot/commit/7128cc9aea1cc668842c98c6f2b79e2f9a4b498e))
* **editor:** drag a crop handle on the canvas edge instead of applying the crop ([#1296](https://github.com/LorcanChinnock/shot/issues/1296)) ([b48c225](https://github.com/LorcanChinnock/shot/commit/b48c22543cd144803becb41513ada386cd769a2b))
* **editor:** draw a new mark next to the one just drawn instead of resizing it ([#1297](https://github.com/LorcanChinnock/shot/issues/1297)) ([3a9a023](https://github.com/LorcanChinnock/shot/commit/3a9a02311076f2b8f41b7eddcd439a56e5826af3))
* **editor:** fade the canvas hint and zoom control off the picture ([#1299](https://github.com/LorcanChinnock/shot/issues/1299)) ([fefbbc3](https://github.com/LorcanChinnock/shot/commit/fefbbc3c47847e072696c38cfe817a8a2dd351b7))
* **editor:** start a new line in a note with Shift+Return ([#1298](https://github.com/LorcanChinnock/shot/issues/1298)) ([9ebe959](https://github.com/LorcanChinnock/shot/commit/9ebe9591ed7621d77e631412fb6da165225bae0d))

## [0.7.0-beta.88](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.87...v0.7.0-beta.88) (2026-11-13)


### Features

* **capture:** make Browser a page toggle shown in Window mode ([#1283](https://github.com/LorcanChinnock/shot/issues/1283)) ([6c8d371](https://github.com/LorcanChinnock/shot/commit/6c8d371e070841ad7802f8c84ddcdac863f16dda))


### Bug Fixes

* **capture:** keep the capture bar 16 pt clear of the Dock, hidden or not ([#1288](https://github.com/LorcanChinnock/shot/issues/1288)) ([0a7e66c](https://github.com/LorcanChinnock/shot/commit/0a7e66c705a6a4ad8ac41c41c4a9a1058b76fd14))
* **capture:** keep the capture bar above the Dock ([#1285](https://github.com/LorcanChinnock/shot/issues/1285)) ([04123ba](https://github.com/LorcanChinnock/shot/commit/04123baafdb1b9ad07cb53d0995a5204f34bc431))

## [0.7.0-beta.87](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.86...v0.7.0-beta.87) (2026-11-12)


### Bug Fixes

* **editor:** put white and the custom colour in the style bar ([#1278](https://github.com/LorcanChinnock/shot/issues/1278)) ([ac1ff1d](https://github.com/LorcanChinnock/shot/commit/ac1ff1d86f1cac044aa62075cd1259612355563b))

## [0.7.0-beta.86](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.85...v0.7.0-beta.86) (2026-11-12)


### Features

* **capture:** pick the area ratio from the capture bar ([#1276](https://github.com/LorcanChinnock/shot/issues/1276)) ([e658966](https://github.com/LorcanChinnock/shot/commit/e658966c0c951df4fa246a4c493a10451a6f34ab))


### Bug Fixes

* **design:** draw switches like the system ones ([#1273](https://github.com/LorcanChinnock/shot/issues/1273)) ([bdae939](https://github.com/LorcanChinnock/shot/commit/bdae939b00ad1e8b6af0a30abfe35adcaa0bc7c5))

## [0.7.0-beta.85](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.84...v0.7.0-beta.85) (2026-11-12)


### Features

* **capture:** draw the Pick Colour loupe from the redesign board ([#1178](https://github.com/LorcanChinnock/shot/issues/1178)) ([172e1e9](https://github.com/LorcanChinnock/shot/commit/172e1e90bfa4349dcd55f7720820b09aca20228f))
* **capture:** draw the scrolling capture panel from the redesign board ([#1191](https://github.com/LorcanChinnock/shot/issues/1191)) ([73677f2](https://github.com/LorcanChinnock/shot/commit/73677f2dab457339bd1a629d4ca92bdc79a4cc3c))
* **capture:** rebuild the capture bar from the redesign board ([#1161](https://github.com/LorcanChinnock/shot/issues/1161)) ([159cbd9](https://github.com/LorcanChinnock/shot/commit/159cbd935862ea5fa4ef6a444d6e5fbee9405801))
* **capture:** rebuild the countdown panel from the redesign board ([#1164](https://github.com/LorcanChinnock/shot/issues/1164)) ([c63c9d4](https://github.com/LorcanChinnock/shot/commit/c63c9d49b53eb67015fadf5891f2db9f565b93c1))
* **capture:** restyle the area selection from the redesign board ([#1162](https://github.com/LorcanChinnock/shot/issues/1162)) ([f2fd9cc](https://github.com/LorcanChinnock/shot/commit/f2fd9cce594a1f56743351feee6191e4b1dfa03d))
* **capture:** restyle the window, page and screen highlights from the redesign board ([#1163](https://github.com/LorcanChinnock/shot/issues/1163)) ([5c40b35](https://github.com/LorcanChinnock/shot/commit/5c40b35920727b6a9884530331b8df350f3ca32a))
* **capture:** show the browser permission card from the redesign board ([#1192](https://github.com/LorcanChinnock/shot/issues/1192)) ([e001893](https://github.com/LorcanChinnock/shot/commit/e001893294834530968dea388ccc14f7cc534552))
* **design:** dark floating panels and standard window chrome ([#1159](https://github.com/LorcanChinnock/shot/issues/1159)) ([c94d8d9](https://github.com/LorcanChinnock/shot/commit/c94d8d9468b2207eb9ede92c16acecaaeed3eb82))
* **design:** draw ink at 1.5 pt, snapped to whole device pixels ([#1152](https://github.com/LorcanChinnock/shot/issues/1152)) ([0a98cca](https://github.com/LorcanChinnock/shot/commit/0a98cca11a5ddb955af48b2cf73cf19b468c0779))
* **design:** main, secondary, plain and toolbar button styles ([#1156](https://github.com/LorcanChinnock/shot/issues/1156)) ([b9d3b65](https://github.com/LorcanChinnock/shot/commit/b9d3b65bbdd92933c99f386b8b8a43a2f56f4f93))
* **design:** motion helpers and moments of delight ([#1160](https://github.com/LorcanChinnock/shot/issues/1160)) ([549af2f](https://github.com/LorcanChinnock/shot/commit/549af2f8f98a1f70c61b28227cbbb5b9e2e7f3b0))
* **design:** new colour, shape, type and depth tokens in BrutalStyle ([#1151](https://github.com/LorcanChinnock/shot/issues/1151)) ([048fe00](https://github.com/LorcanChinnock/shot/commit/048fe0093a70a63fa683df475473d0d7a28f766c))
* **design:** remove the handwritten notes from empty states ([#1170](https://github.com/LorcanChinnock/shot/issues/1170)) ([1589fa8](https://github.com/LorcanChinnock/shot/commit/1589fa8b18599be87f2f977051d0f70d68271415))
* **design:** switches, checkboxes, segmented controls, pop-up menus and sliders ([#1157](https://github.com/LorcanChinnock/shot/issues/1157)) ([3661384](https://github.com/LorcanChinnock/shot/commit/366138492de29cea35f3aa0145756fe2217243a0))
* **design:** text fields, search, tags, badges, keycaps, tooltips, toasts, progress and empty states ([#1158](https://github.com/LorcanChinnock/shot/issues/1158)) ([1a72249](https://github.com/LorcanChinnock/shot/commit/1a722499d5f5d5cde2e599130e4788c3a9765c15))
* **editor:** add the Canvas menu, soft image shadows and crop badges from the redesign board ([#1207](https://github.com/LorcanChinnock/shot/issues/1207)) ([a94c8ea](https://github.com/LorcanChinnock/shot/commit/a94c8ea1f7bd665b664377b749c8a2ba50b9743b))
* **editor:** add the canvas's zoom control, hint and dotted backdrop from the redesign board ([#1200](https://github.com/LorcanChinnock/shot/issues/1200)) ([cc4b8bd](https://github.com/LorcanChinnock/shot/commit/cc4b8bda7a777afd5c8f406d7a2bb91bc3996700))
* **editor:** float the style bar beside the selection, from the redesign board ([#1199](https://github.com/LorcanChinnock/shot/issues/1199)) ([38c00b1](https://github.com/LorcanChinnock/shot/commit/38c00b19ab19f160cd46f72c1940ae7fa97c1efa))
* **editor:** give crop mode the crop bar from the redesign board ([#1202](https://github.com/LorcanChinnock/shot/issues/1202)) ([7257660](https://github.com/LorcanChinnock/shot/commit/7257660513c37b2be37e54e9e7e99fb61ad7eef5))
* **editor:** one title bar with the tools, a Share menu and Copy, from the redesign board ([#1198](https://github.com/LorcanChinnock/shot/issues/1198)) ([9c7aa45](https://github.com/LorcanChinnock/shot/commit/9c7aa4576df8e12a87fcbf1951b068357f0e063f))
* **editor:** redraw the Layers panel from the redesign board ([#1206](https://github.com/LorcanChinnock/shot/issues/1206)) ([465b463](https://github.com/LorcanChinnock/shot/commit/465b463e7193d12aa2cfa020490ff345d959f7f8))
* **editor:** replace the Style popover with the Style panel from the redesign board ([#1201](https://github.com/LorcanChinnock/shot/issues/1201)) ([14a7490](https://github.com/LorcanChinnock/shot/commit/14a7490747d788c117cd1995105b60c4be66e9ec))
* **gallery:** add the preview and details panel from the redesign board ([#1217](https://github.com/LorcanChinnock/shot/issues/1217)) ([db4f48b](https://github.com/LorcanChinnock/shot/commit/db4f48b206a076e835ee6b6719c9eb1003809bf4))
* **gallery:** draw the empty gallery and ask before the Trash from the redesign board ([#1221](https://github.com/LorcanChinnock/shot/issues/1221)) ([5cf9e5c](https://github.com/LorcanChinnock/shot/commit/5cf9e5cc3252a03a02d0dfa0a99eb24bcfe19c24))
* **gallery:** give the gallery its own window from the redesign board ([#1214](https://github.com/LorcanChinnock/shot/issues/1214)) ([4f40f4b](https://github.com/LorcanChinnock/shot/commit/4f40f4beff3cbdc5a061fed4f62cce81c320dce5))
* **gallery:** give the gallery the board's sidebar of Library, Folders and Tags ([#1215](https://github.com/LorcanChinnock/shot/issues/1215)) ([79408e7](https://github.com/LorcanChinnock/shot/commit/79408e713b4d73fcb4145f6dab931699a246cb15))
* **gallery:** redraw the gallery grid and add a floating selection bar from the redesign board ([#1216](https://github.com/LorcanChinnock/shot/issues/1216)) ([d81d1a2](https://github.com/LorcanChinnock/shot/commit/d81d1a2760b70b71f1d7db4e6a68fefcb55334dc))
* **menu-bar:** add icons and a Recent row of captures to the menu bar menu ([#1168](https://github.com/LorcanChinnock/shot/issues/1168)) ([eeaa0c4](https://github.com/LorcanChinnock/shot/commit/eeaa0c4d52443d34c9df0d08ba1803c9f8f31ff4))
* **onboarding:** draw the welcome window from the redesign board ([#1231](https://github.com/LorcanChinnock/shot/issues/1231)) ([a4175f6](https://github.com/LorcanChinnock/shot/commit/a4175f6083543fccc6a225794e850a2f7481e572))
* **quick-access:** add the pin bar from the redesign board ([#1167](https://github.com/LorcanChinnock/shot/issues/1167)) ([7497443](https://github.com/LorcanChinnock/shot/commit/749744365f84677f9963f5d76c38d034b55edb50))
* **quick-access:** restyle the card from the redesign board ([#1165](https://github.com/LorcanChinnock/shot/issues/1165)) ([2bf1e56](https://github.com/LorcanChinnock/shot/commit/2bf1e56dbf656898e2039f5c63aef77ab9e92c7a))
* **quick-access:** stack older cards behind the newest ([#1166](https://github.com/LorcanChinnock/shot/issues/1166)) ([1d6385a](https://github.com/LorcanChinnock/shot/commit/1d6385ac6bd8b32263becc6726e6a0e8fa79d995))
* **recording:** ask before recovering a recording, from the redesign board ([#1197](https://github.com/LorcanChinnock/shot/issues/1197)) ([a7cfeff](https://github.com/LorcanChinnock/shot/commit/a7cfeffa7fe30928e6329edc9bf2e58fdd5ae041))
* **recording:** draw the camera bubble from the redesign board ([#1196](https://github.com/LorcanChinnock/shot/issues/1196)) ([b8805b2](https://github.com/LorcanChinnock/shot/commit/b8805b272ca82db0b9f4439dbc5d314e36c292a7))
* **recording:** draw the check-before-recording panel from the redesign board ([#1193](https://github.com/LorcanChinnock/shot/issues/1193)) ([aaee11b](https://github.com/LorcanChinnock/shot/commit/aaee11b67e52f4b5d8579e585540eff16240f2e4))
* **recording:** draw the recording border and click rings from the redesign board ([#1195](https://github.com/LorcanChinnock/shot/issues/1195)) ([d3cce9d](https://github.com/LorcanChinnock/shot/commit/d3cce9dc7c35f4101bc977ea6762f1d670f3b532))
* **recording:** draw the recording controls and menu bar timer from the redesign board ([#1194](https://github.com/LorcanChinnock/shot/issues/1194)) ([1b6a2fa](https://github.com/LorcanChinnock/shot/commit/1b6a2fa83f90a863f1e18d6a01c05e6b4a5ffc9b))
* redesign Shot, native first with ink where it counts ([#1259](https://github.com/LorcanChinnock/shot/issues/1259)) ([36e84f8](https://github.com/LorcanChinnock/shot/commit/36e84f81eeb4d4272d05d4943a608a3fc506135f))
* **settings:** redraw the About pane from the redesign board ([#1229](https://github.com/LorcanChinnock/shot/issues/1229)) ([0a18db8](https://github.com/LorcanChinnock/shot/commit/0a18db88baf4039e8504245feaa694f8bf279196))
* **settings:** redraw the Capture pane from the redesign board ([#1224](https://github.com/LorcanChinnock/shot/issues/1224)) ([07bdb1e](https://github.com/LorcanChinnock/shot/commit/07bdb1e9d74f399fffdc8e4321779d7e784396d9))
* **settings:** redraw the General pane from the redesign board ([#1223](https://github.com/LorcanChinnock/shot/issues/1223)) ([8fe13f6](https://github.com/LorcanChinnock/shot/commit/8fe13f6cbf5f57a6d84515f98dd9fd60b304a231))
* **settings:** redraw the Quick Access pane from the redesign board ([#1225](https://github.com/LorcanChinnock/shot/issues/1225)) ([56f6de4](https://github.com/LorcanChinnock/shot/commit/56f6de4f50da110d86450eaebdfe44d2b246f789))
* **settings:** redraw the Recording pane from the redesign board ([#1226](https://github.com/LorcanChinnock/shot/issues/1226)) ([326533e](https://github.com/LorcanChinnock/shot/commit/326533e7878a92f779050e0ae817a7bf4029c142))
* **settings:** redraw the Settings window and sidebar with search from the redesign board ([#1222](https://github.com/LorcanChinnock/shot/issues/1222)) ([6453531](https://github.com/LorcanChinnock/shot/commit/64535312d55c6fed2d0adde93e359afedc705263))
* **settings:** redraw the Shortcuts pane from the redesign board ([#1227](https://github.com/LorcanChinnock/shot/issues/1227)) ([c1346fa](https://github.com/LorcanChinnock/shot/commit/c1346fa676396ad896516df9181b45d62388df8c))
* **toast:** match the redesign board's toast and move it to the Quick Access corner ([#1171](https://github.com/LorcanChinnock/shot/issues/1171)) ([25a6e70](https://github.com/LorcanChinnock/shot/commit/25a6e7037887a2ff995dfe5170934b4f29911a68))
* **updates:** draw the update prompt from the redesign board ([#1230](https://github.com/LorcanChinnock/shot/issues/1230)) ([9e1180d](https://github.com/LorcanChinnock/shot/commit/9e1180d6e41c59be90b28465dc12be910f762877))
* **video:** give crop mode and the clip handles the image editor's look from the redesign board ([#1213](https://github.com/LorcanChinnock/shot/issues/1213)) ([21af9f6](https://github.com/LorcanChinnock/shot/commit/21af9f64d5ad9f21064127b4abd4031c3b00e826))
* **video:** give the video editor the title bar from the redesign board ([#1208](https://github.com/LorcanChinnock/shot/issues/1208)) ([4105138](https://github.com/LorcanChinnock/shot/commit/4105138d77cacd10b7178d5894588862069ddfcc))
* **video:** move the export options into a side panel from the redesign board ([#1211](https://github.com/LorcanChinnock/shot/issues/1211)) ([3f91c1c](https://github.com/LorcanChinnock/shot/commit/3f91c1c1a0d598e6d36e164729717695b96ea84c))
* **video:** move the Inspector into a side panel from the redesign board ([#1212](https://github.com/LorcanChinnock/shot/issues/1212)) ([5d7ee3b](https://github.com/LorcanChinnock/shot/commit/5d7ee3bbc6e82425202a28a2aaed6901ce154f92))
* **video:** put the drawing tools in a column beside the video from the redesign board ([#1209](https://github.com/LorcanChinnock/shot/issues/1209)) ([b382b6d](https://github.com/LorcanChinnock/shot/commit/b382b6d2257ebd6c352e3c78f979a93bb27ed78a))
* **video:** redraw the playback controls and timeline from the redesign board ([#1210](https://github.com/LorcanChinnock/shot/issues/1210)) ([cfbc92c](https://github.com/LorcanChinnock/shot/commit/cfbc92c59a25a8e9a6dabfa3b50c0d8178bb4e57))


### Bug Fixes

* **a11y:** show focus on the Layers list and gallery folder rows ([#1271](https://github.com/LorcanChinnock/shot/issues/1271)) ([96869f3](https://github.com/LorcanChinnock/shot/commit/96869f3dec66a1d3206aa1837dee64b96a5b6cae))
* **design:** check every redesigned screen for accessibility ([#1238](https://github.com/LorcanChinnock/shot/issues/1238)) ([6bd16be](https://github.com/LorcanChinnock/shot/commit/6bd16be383f8fcb4c88b489ab39ba7aebcf6ba6c))
* **design:** check every redesigned screen in long languages ([#1239](https://github.com/LorcanChinnock/shot/issues/1239)) ([0403025](https://github.com/LorcanChinnock/shot/commit/04030253d9cf6007e6becba3b547331c93841b32))
* **design:** check every redesigned window in dark ([#1232](https://github.com/LorcanChinnock/shot/issues/1232)) ([c667883](https://github.com/LorcanChinnock/shot/commit/c667883aabe14f26ec40c6d4dd39a6917636775e))
* **design:** show the accent halo on plain-styled buttons ([#1270](https://github.com/LorcanChinnock/shot/issues/1270)) ([82d3b16](https://github.com/LorcanChinnock/shot/commit/82d3b160bf785aa02baa301b196e3e8a4ec1ed37))
* **editor:** fit the title bar at the Larger text size ([#1264](https://github.com/LorcanChinnock/shot/issues/1264)) ([f8f2424](https://github.com/LorcanChinnock/shot/commit/f8f24241bd6f4f19790df7016c00ed00283c4377)), closes [#1251](https://github.com/LorcanChinnock/shot/issues/1251)
* **editor:** keep the text being typed on Esc or any tool change ([#1269](https://github.com/LorcanChinnock/shot/issues/1269)) ([e7cc1bd](https://github.com/LorcanChinnock/shot/commit/e7cc1bddcf5a46ccd323e16911888b95335bf2ca))
* **editor:** open Layers and the Inspector closed in every window ([#1268](https://github.com/LorcanChinnock/shot/issues/1268)) ([6f28aea](https://github.com/LorcanChinnock/shot/commit/6f28aeabc4e54303a6a6b047b95e7f69a0639137))
* **editor:** start a crop at the shape the crop bar shows ([#1266](https://github.com/LorcanChinnock/shot/issues/1266)) ([01b3b2e](https://github.com/LorcanChinnock/shot/commit/01b3b2e8d1738204ddb2bef94f19594d339f7f55))
* **settings:** Tab goes down the whole sidebar before the pane ([#1265](https://github.com/LorcanChinnock/shot/issues/1265)) ([9963869](https://github.com/LorcanChinnock/shot/commit/9963869a35ae8c338fcb469a51b50bd4556dda3b)), closes [#1252](https://github.com/LorcanChinnock/shot/issues/1252)


### Performance Improvements

* **design:** time the menu, Quick Access and windows, and stop arrow keys rebuilding the selection bar ([#1240](https://github.com/LorcanChinnock/shot/issues/1240)) ([f9f43ab](https://github.com/LorcanChinnock/shot/commit/f9f43ab1a687f4a75fb4c58c4357467af9320321))

## [0.7.0-beta.84](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.83...v0.7.0-beta.84) (2026-11-05)


### Features

* **capture:** replace the Browser target with a browser-page setting on Window ([#1149](https://github.com/LorcanChinnock/shot/issues/1149)) ([31ebfe3](https://github.com/LorcanChinnock/shot/commit/31ebfe3df4d4e5f4c3b3933267f6ed211b7dc1ad))

## [0.7.0-beta.83](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.82...v0.7.0-beta.83) (2026-11-05)


### Bug Fixes

* **editor:** click edits and drag moves text and notes under their own tool ([#1146](https://github.com/LorcanChinnock/shot/issues/1146)) ([b0e7b95](https://github.com/LorcanChinnock/shot/commit/b0e7b95b1437c3c2643108d46db21d3ad129dfc5))
* **gallery:** let the main window shrink and keep tiles one size ([#1144](https://github.com/LorcanChinnock/shot/issues/1144)) ([dae394a](https://github.com/LorcanChinnock/shot/commit/dae394ad0f8d386e3c0149ce08ea933831d4c335))

## [0.7.0-beta.82](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.81...v0.7.0-beta.82) (2026-11-04)


### Bug Fixes

* title bar buttons click, the end trim handle drags, and the webcam starts live ([#1141](https://github.com/LorcanChinnock/shot/issues/1141)) ([e56b55f](https://github.com/LorcanChinnock/shot/commit/e56b55fa485ff812e61fae86e0d3c38ba338bf12))

## [0.7.0-beta.81](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.80...v0.7.0-beta.81) (2026-11-04)


### Bug Fixes

* **video-editor:** title bar buttons click instead of dragging, and the playhead stays on a trim edge ([#1138](https://github.com/LorcanChinnock/shot/issues/1138)) ([67ea716](https://github.com/LorcanChinnock/shot/commit/67ea71652af837966e0ad37740e41897f889f6b5))

## [0.7.0-beta.80](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.79...v0.7.0-beta.80) (2026-11-03)


### Features

* **overlay:** fade the capture overlay's bar out ([#1048](https://github.com/LorcanChinnock/shot/issues/1048)) ([092a453](https://github.com/LorcanChinnock/shot/commit/092a453ff7bdbf3042ecffb568280eec83964db0))

## [0.7.0-beta.79](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.78...v0.7.0-beta.79) (2026-11-03)


### Features

* **capture:** a minimal capture overlay and minimal first-run defaults ([#1042](https://github.com/LorcanChinnock/shot/issues/1042)) ([6e967ff](https://github.com/LorcanChinnock/shot/commit/6e967ff70923d7da819d7b7e723ca3a9f3ecf583))
* **capture:** make scrolling capture reliable, with a lab to find the bugs and a final pass over all the frames ([#1028](https://github.com/LorcanChinnock/shot/issues/1028)) ([5b0700c](https://github.com/LorcanChinnock/shot/commit/5b0700ca8d70de5855cf2b0b1616918607fe5119))


### Bug Fixes

* **capture:** keep a fading scroll bar out of a long thread's last screenful and save a copy of the image ([#1037](https://github.com/LorcanChinnock/shot/issues/1037)) ([77af985](https://github.com/LorcanChinnock/shot/commit/77af98556a62ddeb7fa3eb7d82da35417ba2eead))
* **capture:** keep a floating button near the bottom from being taken for a bar and from repeating in the preview ([#1038](https://github.com/LorcanChinnock/shot/issues/1038)) ([bc2b376](https://github.com/LorcanChinnock/shot/commit/bc2b376d7c6702545eaa796e232f72250c8cc114))
* **capture:** keep a pinned list inside a margin out of the image when each scroll step is tall ([#1034](https://github.com/LorcanChinnock/shot/issues/1034)) ([2f40fea](https://github.com/LorcanChinnock/shot/commit/2f40fea0d7f946414b175e9fce68ae57f5334ff7))
* **capture:** line up odd moves on rows that look alike and keep a wide pinned column out of the image ([#1033](https://github.com/LorcanChinnock/shot/issues/1033)) ([acf0d74](https://github.com/LorcanChinnock/shot/commit/acf0d74af8ed56eb64c2b3abf35db6ace9a2af27))
* **capture:** line up scrolling capture on rows that look alike and under tall sticky bars ([#1032](https://github.com/LorcanChinnock/shot/issues/1032)) ([5647293](https://github.com/LorcanChinnock/shot/commit/564729386ccd63c2c1744a2e33603879e1d4601a))
* **capture:** refresh the scroll preview where a frame first sees pixels inside the part it shares with the last ([#1039](https://github.com/LorcanChinnock/shot/issues/1039)) ([719766f](https://github.com/LorcanChinnock/shot/commit/719766f9bb8767dc85b3006255c17d0e1b5b1bf9))

## [0.7.0-beta.78](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.77...v0.7.0-beta.78) (2026-11-01)


### Features

* **capture:** always hide Shot's overlays from captures, keep Settings capturable ([#1015](https://github.com/LorcanChinnock/shot/issues/1015)) ([eace8dc](https://github.com/LorcanChinnock/shot/commit/eace8dcd36d793560555cca2b82b14dfa36c3e71))
* **gallery:** folders and tags to organise captures ([#1011](https://github.com/LorcanChinnock/shot/issues/1011)) ([2d9e128](https://github.com/LorcanChinnock/shot/commit/2d9e128a229bad541d1e0ceda507ee3a8cbe4989))
* **release:** add an uninstall script ([#1018](https://github.com/LorcanChinnock/shot/issues/1018)) ([87f2ed2](https://github.com/LorcanChinnock/shot/commit/87f2ed2d52dc9c1ada3115b0186bb231a6bf4d79))
* **release:** install with a curl command and drop Homebrew ([#1013](https://github.com/LorcanChinnock/shot/issues/1013)) ([75eb01c](https://github.com/LorcanChinnock/shot/commit/75eb01c8fb23dd28b5188470ea33deb352b8e781))

## [0.7.0-beta.77](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.76...v0.7.0-beta.77) (2026-10-30)


### Features

* **capture:** ask for Accessibility in onboarding, Settings and Browser mode ([#1006](https://github.com/LorcanChinnock/shot/issues/1006)) ([57e88a8](https://github.com/LorcanChinnock/shot/commit/57e88a8e11f76690d94fdf202f27420efa5f9479))
* **editor:** Save goes over Shot's own captures, keeping the original to revert to ([#1009](https://github.com/LorcanChinnock/shot/issues/1009)) ([fb7e265](https://github.com/LorcanChinnock/shot/commit/fb7e2656fe06a866431ea0e4bb13ed67e1d78d14))

## [0.7.0-beta.76](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.75...v0.7.0-beta.76) (2026-10-30)


### Features

* **capture:** Browser capture mode, remembered modes, Scroll toggle, no Copy Text ([#991](https://github.com/LorcanChinnock/shot/issues/991)) ([be1d66e](https://github.com/LorcanChinnock/shot/commit/be1d66e04931d0508113e76525675d984d06691b))
* **capture:** Capture Scrolling Area ([#971](https://github.com/LorcanChinnock/shot/issues/971)) ([a1993f3](https://github.com/LorcanChinnock/shot/commit/a1993f337930255141b2c61bae40a899ea94851b))


### Bug Fixes

* **video-editor:** keep a selected annotation clip through undo and redo ([#998](https://github.com/LorcanChinnock/shot/issues/998)) ([2686ade](https://github.com/LorcanChinnock/shot/commit/2686ade24138429d737ffd956a8002366bb9b236))

## [0.7.0-beta.75](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.74...v0.7.0-beta.75) (2026-10-29)


### Features

* **capture:** replace the capture and record actions with Screenshot and Record ([#973](https://github.com/LorcanChinnock/shot/issues/973)) ([e3e5baa](https://github.com/LorcanChinnock/shot/commit/e3e5baab0cd0d0236c6c96ef04ea58e89a4d0ef7))


### Bug Fixes

* **shortcuts:** leave ⌘⇧3 with macOS when Shot takes over the screenshot keys ([#976](https://github.com/LorcanChinnock/shot/issues/976)) ([4e5f3d1](https://github.com/LorcanChinnock/shot/commit/4e5f3d1cbd3c25f4cff1857dba5207d740f100ba))

## [0.7.0-beta.74](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.73...v0.7.0-beta.74) (2026-10-27)


### Bug Fixes

* **quick-access:** remove Focus Quick Access ([#948](https://github.com/LorcanChinnock/shot/issues/948)) ([246d8bf](https://github.com/LorcanChinnock/shot/commit/246d8bf36bd095e938fd8eb6a00e3ab8c6829197)), closes [#947](https://github.com/LorcanChinnock/shot/issues/947)

## [0.7.0-beta.73](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.72...v0.7.0-beta.73) (2026-10-26)


### ⚠ BREAKING CHANGES

* remove Copy Alt Text, Copy Bug Report and Add Captions ([#935](https://github.com/LorcanChinnock/shot/issues/935))
* stop embedding a capture record in images and drop gallery origins ([#934](https://github.com/LorcanChinnock/shot/issues/934))
* remove the shot command, MCP server and agent features ([#933](https://github.com/LorcanChinnock/shot/issues/933))

### Features

* remove Copy Alt Text, Copy Bug Report and Add Captions ([#935](https://github.com/LorcanChinnock/shot/issues/935)) ([b4f8142](https://github.com/LorcanChinnock/shot/commit/b4f8142096a5f7c1534dc1f38aa35dfc010d794d))
* remove the shot command, MCP server and agent features ([#933](https://github.com/LorcanChinnock/shot/issues/933)) ([d268bf9](https://github.com/LorcanChinnock/shot/commit/d268bf98875383d1b5c6957b6c36f17af8800f71))
* stop embedding a capture record in images and drop gallery origins ([#934](https://github.com/LorcanChinnock/shot/issues/934)) ([5c16f1a](https://github.com/LorcanChinnock/shot/commit/5c16f1abeb9f82e5874a351389a0780a89639128))


### Bug Fixes

* **gallery:** keep the toolbar inside its column at larger text sizes ([#919](https://github.com/LorcanChinnock/shot/issues/919)) ([768d444](https://github.com/LorcanChinnock/shot/commit/768d444e945f8a651b6b52a141173df757494b9c))

## [0.7.0-beta.72](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.71...v0.7.0-beta.72) (2026-10-25)


### Features

* **settings:** make rarely used hotkey actions menu-only ([#901](https://github.com/LorcanChinnock/shot/issues/901)) ([9b8ec8a](https://github.com/LorcanChinnock/shot/commit/9b8ec8a4de4010362e36cef4af6f1af67c2a5cda))

## [0.7.0-beta.71](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.70...v0.7.0-beta.71) (2026-10-25)


### Features

* **site:** remake the site with motion, dark mode and a sharper guide ([#876](https://github.com/LorcanChinnock/shot/issues/876)) ([d8cbc43](https://github.com/LorcanChinnock/shot/commit/d8cbc436a2c31f34b7240721bf2fea34d0e5873c))


### Bug Fixes

* **bug-report:** say the on-device wait can take a minute and let it be cancelled ([#877](https://github.com/LorcanChinnock/shot/issues/877)) ([66cbf97](https://github.com/LorcanChinnock/shot/commit/66cbf976fb54f08565b66e89624aac7c2b1745b8))
* **media:** build test video frames in plain memory and check every step ([#863](https://github.com/LorcanChinnock/shot/issues/863)) ([61c9114](https://github.com/LorcanChinnock/shot/commit/61c9114f42f7ca406bbe2740ed144b82e87a38ea))
* **media:** stop the solid video fixture waiting forever on a failed writer ([#865](https://github.com/LorcanChinnock/shot/issues/865)) ([79cc03f](https://github.com/LorcanChinnock/shot/commit/79cc03fffb625211bd0880075cdee6ad5d9d6ab6))

## [0.7.0-beta.70](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.69...v0.7.0-beta.70) (2026-10-23)


### Features

* **ai:** copy a bug report from a capture or recording ([#839](https://github.com/LorcanChinnock/shot/issues/839)) ([d3d4ad5](https://github.com/LorcanChinnock/shot/commit/d3d4ad59526e52b2de209964610d643765da9827))
* **ai:** Copy Bug Report in the video editor ([#841](https://github.com/LorcanChinnock/shot/issues/841)) ([5ae1b84](https://github.com/LorcanChinnock/shot/commit/5ae1b84bade2b2c3196f1d3a802078545b81fe16))


### Bug Fixes

* **ai:** Copy Bug Report copes with a flagged screenshot and a capture with no bug ([#843](https://github.com/LorcanChinnock/shot/issues/843)) ([9f2f67f](https://github.com/LorcanChinnock/shot/commit/9f2f67fc3958dfec8e23c69ffb9898fda7eb3e61))

## [0.7.0-beta.69](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.68...v0.7.0-beta.69) (2026-10-23)


### Features

* **ai:** bring your own provider with the Anthropic Messages format ([#836](https://github.com/LorcanChinnock/shot/issues/836)) ([640af0c](https://github.com/LorcanChinnock/shot/commit/640af0c87f1ace256be46828ad538a6958598b0d))
* **ai:** bring your own provider with the OpenAI-compatible format ([#831](https://github.com/LorcanChinnock/shot/issues/831)) ([bd79318](https://github.com/LorcanChinnock/shot/commit/bd79318578f392cabdec2734a554d4e78503428e))
* **editor:** Reset in the image editor's tool options ([#838](https://github.com/LorcanChinnock/shot/issues/838)) ([70e7054](https://github.com/LorcanChinnock/shot/commit/70e7054a8e4b415a10c1ea94f944066c815901b4))
* **editor:** Reset in the Style popover ([#834](https://github.com/LorcanChinnock/shot/issues/834)) ([cc85f91](https://github.com/LorcanChinnock/shot/commit/cc85f9157a3351d7635766df70e12db9145a6e6a))
* **video-editor:** Reset in the clip inspector ([#835](https://github.com/LorcanChinnock/shot/issues/835)) ([4df99ed](https://github.com/LorcanChinnock/shot/commit/4df99ed88b10238323c2180964c8b5a9d1ae8660))
* **video-editor:** Reset in the export options ([#837](https://github.com/LorcanChinnock/shot/issues/837)) ([4442e81](https://github.com/LorcanChinnock/shot/commit/4442e8152f5ec17b7844150f903bdfa93a3ae405))


### Bug Fixes

* **ai:** suggest gemma3 for Ollama and say what the comparison found ([#833](https://github.com/LorcanChinnock/shot/issues/833)) ([1e741f9](https://github.com/LorcanChinnock/shot/commit/1e741f9e63c471693698a45f341f4a394a8a363b))

## [0.7.0-beta.68](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.67...v0.7.0-beta.68) (2026-10-22)


### Features

* **agents:** build the Send to Agent prompt from a capture's marks ([#803](https://github.com/LorcanChinnock/shot/issues/803)) ([e4f3881](https://github.com/LorcanChinnock/shot/commit/e4f3881846142bba78205b597ec9b91bb6915b14))
* **agents:** send a capture to an agent that's already waiting ([#810](https://github.com/LorcanChinnock/shot/issues/810)) ([71f5396](https://github.com/LorcanChinnock/shot/commit/71f5396d3f9d413a4a1c5e06159029e0d037a0b5))
* **agents:** Send to Agent from Quick Access, the editor and the gallery ([#812](https://github.com/LorcanChinnock/shot/issues/812)) ([fbae023](https://github.com/LorcanChinnock/shot/commit/fbae023f99d2ee30c9cb9e1c943c75299c374a0f))
* **editor:** alt text on request with Apple's on-device model ([#807](https://github.com/LorcanChinnock/shot/issues/807)) ([e1ee278](https://github.com/LorcanChinnock/shot/commit/e1ee27867c2ccebd03f20c9ad44d8279697681cb))
* **editor:** draw a box behind text that has a fill ([#808](https://github.com/LorcanChinnock/shot/issues/808)) ([af54125](https://github.com/LorcanChinnock/shot/commit/af541251d1bbac5479e886b569121eee830b7228))
* **editor:** translate the text in a capture ([#806](https://github.com/LorcanChinnock/shot/issues/806)) ([1791476](https://github.com/LorcanChinnock/shot/commit/179147628e84521b2589f87c1feebed968329bf0))
* **video-editor:** captions from your narration ([#809](https://github.com/LorcanChinnock/shot/issues/809)) ([8980beb](https://github.com/LorcanChinnock/shot/commit/8980beb423d5b4aea51062200fcc4d83076c9a9a))
* **video-editor:** suggest trimming idle time at the start and end ([#805](https://github.com/LorcanChinnock/shot/issues/805)) ([fa3f420](https://github.com/LorcanChinnock/shot/commit/fa3f420c60229fc56c21fc3abdb4683ceac30763))


### Bug Fixes

* **text:** read text one image at a time so reads can't hang ([#820](https://github.com/LorcanChinnock/shot/issues/820)) ([1b6a260](https://github.com/LorcanChinnock/shot/commit/1b6a260ba23eeae0fd92459e718bd5e23fbadf8c))
* **text:** read text with the fast model when the accurate one can't run ([#818](https://github.com/LorcanChinnock/shot/issues/818)) ([b58a0bd](https://github.com/LorcanChinnock/shot/commit/b58a0bd8b4518ef4c076a4e4d6eedce3e28a6d4b))

## [0.7.0-beta.67](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.66...v0.7.0-beta.67) (2026-10-22)


### Features

* **linux:** capture on Wayland through xdg-desktop-portal ([#786](https://github.com/LorcanChinnock/shot/issues/786)) ([3ae25f8](https://github.com/LorcanChinnock/shot/commit/3ae25f8df1740da35b64fa64df9defc26019fd42))
* **linux:** capture screens, windows and areas on X11 ([#784](https://github.com/LorcanChinnock/shot/issues/784)) ([5d4f4c1](https://github.com/LorcanChinnock/shot/commit/5d4f4c14a1b32437deae9f857b1b3f305549e75e))
* **linux:** read, trim and join video through ffprobe and ffmpeg ([#787](https://github.com/LorcanChinnock/shot/issues/787)) ([4a67e35](https://github.com/LorcanChinnock/shot/commit/4a67e35021828469fdd4f845c18743e278636f02))
* **linux:** record on Wayland through the ScreenCast portal and PipeWire ([#792](https://github.com/LorcanChinnock/shot/issues/792)) ([5a507a4](https://github.com/LorcanChinnock/shot/commit/5a507a4c3db7d937ec443230c2b27f1e77c0eac1))
* **linux:** record on X11 ([#791](https://github.com/LorcanChinnock/shot/issues/791)) ([56eb040](https://github.com/LorcanChinnock/shot/commit/56eb040cfd642131c58ccb801193960827116543))
* **linux:** run the video and GIF commands and MCP tools on ffmpeg ([#789](https://github.com/LorcanChinnock/shot/issues/789)) ([569ee0f](https://github.com/LorcanChinnock/shot/commit/569ee0f01de8fc89e3061e8023f1745fc1398ca1))
* **linux:** write video and read drawn projects through ffmpeg ([#788](https://github.com/LorcanChinnock/shot/issues/788)) ([d83757f](https://github.com/LorcanChinnock/shot/commit/d83757ffbde43c2c3c8224b777466b3a303dac2f))

## [0.7.0-beta.66](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.65...v0.7.0-beta.66) (2026-10-21)


### Bug Fixes

* **agents:** stop Install's command on time when the app is busy ([#782](https://github.com/LorcanChinnock/shot/issues/782)) ([002cecc](https://github.com/LorcanChinnock/shot/commit/002cecc7830ca1d9b4e99ee752cc9c88b8db31c2))

## [0.7.0-beta.65](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.64...v0.7.0-beta.65) (2026-10-21)


### Features

* **agents:** build shot on Linux ([#763](https://github.com/LorcanChinnock/shot/issues/763)) ([367ff11](https://github.com/LorcanChinnock/shot/commit/367ff11e8eb1d74a29df871dddd8b55373585b7a))
* **editor:** vertical alignment for sticky note text ([#766](https://github.com/LorcanChinnock/shot/issues/766)) ([d0bd018](https://github.com/LorcanChinnock/shot/commit/d0bd01886c94b35175eb0d7f33cbb3eb66162613))
* **linux:** `shot serve`, the Linux daemon, behind a `ScreenCapturer` protocol ([#780](https://github.com/LorcanChinnock/shot/issues/780)) ([317c663](https://github.com/LorcanChinnock/shot/commit/317c6631e72edb8966f6b21b2082d6e6beca739b))
* **linux:** a portable frame compositor on `Canvas` ([#778](https://github.com/LorcanChinnock/shot/issues/778)) ([b392203](https://github.com/LorcanChinnock/shot/commit/b39220368ccefa24717b2bd428a0cea83cc083b8))
* **linux:** draw through Cairo behind `Canvas` ([#768](https://github.com/LorcanChinnock/shot/issues/768)) ([2f2ded7](https://github.com/LorcanChinnock/shot/commit/2f2ded7208672544c6184bd30506bc4938654732))
* **linux:** image commands and MCP tools on Linux ([#776](https://github.com/LorcanChinnock/shot/issues/776)) ([22c3707](https://github.com/LorcanChinnock/shot/commit/22c3707adb2e66f40dc11f324809f20d4780d311))
* **linux:** portable blur, pixelate and mask effects behind `ImageEffects` ([#770](https://github.com/LorcanChinnock/shot/issues/770)) ([9ba93e4](https://github.com/LorcanChinnock/shot/commit/9ba93e4d378cb2be94d7ca4dd2253e34575cd21f))
* **linux:** read and write PNG and JPEG through libpng and libjpeg-turbo ([#765](https://github.com/LorcanChinnock/shot/issues/765)) ([458a5ab](https://github.com/LorcanChinnock/shot/commit/458a5ab097acfd411ba5fe92e1001b1599697b64))
* **linux:** shape text through Pango behind `TextShaper` ([#769](https://github.com/LorcanChinnock/shot/issues/769)) ([dd991a1](https://github.com/LorcanChinnock/shot/commit/dd991a15e273dc8f3621c231ad8b98a52e935378))


### Bug Fixes

* **settings:** scroll smoothly with the native scroller ([#767](https://github.com/LorcanChinnock/shot/issues/767)) ([c01d038](https://github.com/LorcanChinnock/shot/commit/c01d038446cd2be617ffbc0f25d8683389fdd12e))

## [0.7.0-beta.64](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.63...v0.7.0-beta.64) (2026-10-19)


### Features

* **core:** write GIFs with a pure Swift encoder ([#728](https://github.com/LorcanChinnock/shot/issues/728)) ([98cc2bf](https://github.com/LorcanChinnock/shot/commit/98cc2bfff19438cf927f64be670abddbbd28e4d3))

## [0.7.0-beta.63](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.62...v0.7.0-beta.63) (2026-10-18)


### Bug Fixes

* **video-editor:** make the compositor's cancel wait for the frames it's drawing ([#707](https://github.com/LorcanChinnock/shot/issues/707)) ([d9fbfc1](https://github.com/LorcanChinnock/shot/commit/d9fbfc1c7e89ee863322b3e9d29877a4e3a917e0))

## [0.7.0-beta.62](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.61...v0.7.0-beta.62) (2026-10-18)


### Bug Fixes

* **agents:** install into Devin Desktop's new MCP config, formerly Windsurf ([#702](https://github.com/LorcanChinnock/shot/issues/702)) ([2700b54](https://github.com/LorcanChinnock/shot/commit/2700b54bddd8c16680ad6a4196d147c1c082dc31))
* **agents:** make Install's 60-second limit stop the shell ([#699](https://github.com/LorcanChinnock/shot/issues/699)) ([220e510](https://github.com/LorcanChinnock/shot/commit/220e5107eff0ba279930632934e11d05725d19de))

## [0.7.0-beta.61](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.60...v0.7.0-beta.61) (2026-10-17)


### Features

* **design:** dark mode for the overlay's chips and the recording handles ([#679](https://github.com/LorcanChinnock/shot/issues/679)) ([ebfe340](https://github.com/LorcanChinnock/shot/commit/ebfe340d01e85ac535b8572a1d12d50c601082c5))
* **menu-bar:** show a countdown and an update badge on the menu bar icon ([#682](https://github.com/LorcanChinnock/shot/issues/682)) ([685d3e3](https://github.com/LorcanChinnock/shot/commit/685d3e3cc0a7aa61eccae39be2ab6ec0eff05960))

## [0.7.0-beta.60](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.59...v0.7.0-beta.60) (2026-10-16)


### Bug Fixes

* **design:** show the overlay scroll bar when the pointer is over its edge ([#674](https://github.com/LorcanChinnock/shot/issues/674)) ([ae540a0](https://github.com/LorcanChinnock/shot/commit/ae540a06f03f44d2fdf71789c496f04a2a5d7367))

## [0.7.0-beta.59](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.58...v0.7.0-beta.59) (2026-10-16)


### Bug Fixes

* **design:** keep the system scroller for overlay scroll bars ([#671](https://github.com/LorcanChinnock/shot/issues/671)) ([0661e5b](https://github.com/LorcanChinnock/shot/commit/0661e5b82b95c311f94939d0259216ecc5fe712a))

## [0.7.0-beta.58](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.57...v0.7.0-beta.58) (2026-10-16)


### Bug Fixes

* **menu:** show the update item after Settings ([#666](https://github.com/LorcanChinnock/shot/issues/666)) ([632fba5](https://github.com/LorcanChinnock/shot/commit/632fba5afabeec7652475d48f92590b5999caf6a))

## [0.7.0-beta.57](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.56...v0.7.0-beta.57) (2026-10-16)


### Features

* **menu:** bring back Check for Updates… in the menu bar menu ([#663](https://github.com/LorcanChinnock/shot/issues/663)) ([05095d9](https://github.com/LorcanChinnock/shot/commit/05095d9b6bdc6146d484c42228974dcc3e05fcd7))

## [0.7.0-beta.56](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.55...v0.7.0-beta.56) (2026-10-16)


### Features

* **design:** follow the system appearance, with Settings › General › Appearance ([#660](https://github.com/LorcanChinnock/shot/issues/660)) ([ccf9345](https://github.com/LorcanChinnock/shot/commit/ccf93458fcea53b50bab53849116d3b398ace61a))

## [0.7.0-beta.55](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.54...v0.7.0-beta.55) (2026-10-16)


### Features

* **agents:** list popular AI assistants and agents by name, with an Install button ([#639](https://github.com/LorcanChinnock/shot/issues/639)) ([413f4f8](https://github.com/LorcanChinnock/shot/commit/413f4f8324a2e942bcb372b87f33fbf17d54a6c8))

## [0.7.0-beta.54](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.53...v0.7.0-beta.54) (2026-10-15)


### Features

* **design:** use the system scroll bar ([#636](https://github.com/LorcanChinnock/shot/issues/636)) ([66d2f6d](https://github.com/LorcanChinnock/shot/commit/66d2f6d57fd91f047c0286fd42e88108a938ac7b))


### Bug Fixes

* **gallery:** place the grid's rows so the scroll bar holds still ([#638](https://github.com/LorcanChinnock/shot/issues/638)) ([01b7b95](https://github.com/LorcanChinnock/shot/commit/01b7b958d4ba452f1699435ffb4c84210323c603))

## [0.7.0-beta.53](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.52...v0.7.0-beta.53) (2026-10-15)


### Features

* **menu:** trim the menu bar menu to capture and record ([#627](https://github.com/LorcanChinnock/shot/issues/627)) ([844ffa3](https://github.com/LorcanChinnock/shot/commit/844ffa39f44e323e99cc892b4fca1d979ce8fcaf))


### Bug Fixes

* **design:** give the scroll bar room and a lighter track ([#625](https://github.com/LorcanChinnock/shot/issues/625)) ([d1883e2](https://github.com/LorcanChinnock/shot/commit/d1883e2d5404cc5e592279c118d9d96aba39c909))
* **editor:** scroll the Layers list while a dragged layer is held at its edge ([#626](https://github.com/LorcanChinnock/shot/issues/626)) ([938e090](https://github.com/LorcanChinnock/shot/commit/938e0904539bd096597025ab43a1b31643bf59ca))
* **settings:** grant permissions from Settings › About ([#605](https://github.com/LorcanChinnock/shot/issues/605)) ([16260d7](https://github.com/LorcanChinnock/shot/commit/16260d7ac9fffb60f031d747c9f519093209b9d0))

## [0.7.0-beta.52](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.51...v0.7.0-beta.52) (2026-10-14)


### Features

* **a11y:** expose editor annotations to VoiceOver ([#590](https://github.com/LorcanChinnock/shot/issues/590)) ([5cd5661](https://github.com/LorcanChinnock/shot/commit/5cd5661d49c04ee9b0572f06b90a4a67dd44d0f7))
* **agents:** edit images from one JSON spec with shot edit and edit_image ([#579](https://github.com/LorcanChinnock/shot/issues/579)) ([ad98bdb](https://github.com/LorcanChinnock/shot/commit/ad98bdbcd721ca05e49c8ba432ec6e1be1158a8d))
* **agents:** edit videos from one JSON spec with shot edit and edit_video ([#580](https://github.com/LorcanChinnock/shot/issues/580)) ([331cac4](https://github.com/LorcanChinnock/shot/commit/331cac4aff443fc94e9798991b2bdef787b18e0b))
* **agents:** get_frames transcribes what's said in a recording, lined up with its frames ([#583](https://github.com/LorcanChinnock/shot/issues/583)) ([bb4a35f](https://github.com/LorcanChinnock/shot/commit/bb4a35f9ef84a17dcd2a42d1cbe78bd0a3b43ff1))
* **agents:** let an agent ask you to pick what to capture with shot pick and ask_for_capture ([#584](https://github.com/LorcanChinnock/shot/issues/584)) ([c8b0363](https://github.com/LorcanChinnock/shot/commit/c8b03631419cf9a622c7325b5d3617bd8363d79f))
* **agents:** save CLI and MCP edits as live projects with their origin ([#576](https://github.com/LorcanChinnock/shot/issues/576)) ([d0b4944](https://github.com/LorcanChinnock/shot/commit/d0b4944d3bbac376b4081b44cfad5b92fb24f858))
* **editor:** crop placed images ([#582](https://github.com/LorcanChinnock/shot/issues/582)) ([08ad439](https://github.com/LorcanChinnock/shot/commit/08ad439a4e5a776dd518eb73a6afd3f43fd6467a))
* **editor:** reopen every saved version with its layers live ([#574](https://github.com/LorcanChinnock/shot/issues/574)) ([753545e](https://github.com/LorcanChinnock/shot/commit/753545e89173a5ac90b8735417782f4e1900cdbb))
* **gallery:** mark items an agent or the command line made ([#577](https://github.com/LorcanChinnock/shot/issues/577)) ([8e70482](https://github.com/LorcanChinnock/shot/commit/8e70482c25a9eb80712330595f2d1427432a9f72))
* **gallery:** search captures by the text in them, and list_captures query ([#578](https://github.com/LorcanChinnock/shot/issues/578)) ([61e993e](https://github.com/LorcanChinnock/shot/commit/61e993e462b7f85c4475578bb159de7722e252f4))
* **quick-access:** reach Quick Access cards from the keyboard ([#589](https://github.com/LorcanChinnock/shot/issues/589)) ([40c36bb](https://github.com/LorcanChinnock/shot/commit/40c36bb1c68a020564f39fd8625fe5fb16d94057))
* **settings:** a Text size setting for Shot's own windows ([#587](https://github.com/LorcanChinnock/shot/issues/587)) ([a51bef5](https://github.com/LorcanChinnock/shot/commit/a51bef5aaff11a2ca728f05e797f9ca2016c53f9))
* **video-editor:** crop the output frame and individual clips ([#585](https://github.com/LorcanChinnock/shot/issues/585)) ([99db1ce](https://github.com/LorcanChinnock/shot/commit/99db1ce0c2ee8729e5a487d74c6111059f128fb9))
* **video-editor:** keep video edits as projects that reopen live ([#575](https://github.com/LorcanChinnock/shot/issues/575)) ([fa0f4b2](https://github.com/LorcanChinnock/shot/commit/fa0f4b2f531aa9a6ed0457f289a341607ef905af))


### Bug Fixes

* **a11y:** darken Layers panel row buttons and hidden rows under Increase Contrast ([#594](https://github.com/LorcanChinnock/shot/issues/594)) ([2c55d2f](https://github.com/LorcanChinnock/shot/commit/2c55d2f84ba2aa47122bc6ce5d22f36cfdde9e0f))
* **a11y:** honour Increase Contrast in text and glass ([#586](https://github.com/LorcanChinnock/shot/issues/586)) ([0b383ee](https://github.com/LorcanChinnock/shot/commit/0b383ee1173b679237e4192585ad4b698ce23170))
* **a11y:** strengthen dividers and inactive marks under Increase Contrast ([#591](https://github.com/LorcanChinnock/shot/issues/591)) ([377b01e](https://github.com/LorcanChinnock/shot/commit/377b01e9848c848e6c5ba91ea11089cc964fef5b))
* **a11y:** undo a discarded recording with ⌘Z from any app ([#588](https://github.com/LorcanChinnock/shot/issues/588)) ([fa0280c](https://github.com/LorcanChinnock/shot/commit/fa0280c4b8e69c4a66da9057b09ed73564b1f816))
* **editor:** give the Style popover the arrow keys back after the colour editor closes ([#581](https://github.com/LorcanChinnock/shot/issues/581)) ([21a6dd6](https://github.com/LorcanChinnock/shot/commit/21a6dd67ac724756c7ecda3db7e5c2189e6e8d58))


### Performance Improvements

* **gallery:** drive the gallery in perf.sh and time search and filter changes ([#572](https://github.com/LorcanChinnock/shot/issues/572)) ([2c81bc6](https://github.com/LorcanChinnock/shot/commit/2c81bc695b6810bc16a0ee46b147e1becaf0d351))

## [0.7.0-beta.51](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.50...v0.7.0-beta.51) (2026-10-13)


### Bug Fixes

* **a11y:** let the arrow keys reach the Style popover's colour editor ([#567](https://github.com/LorcanChinnock/shot/issues/567)) ([4c3d1a4](https://github.com/LorcanChinnock/shot/commit/4c3d1a4ffdab60ab7f59ffc09a496bc156a57223))
* **editor:** keep stepping a slider while its arrow key is held ([#568](https://github.com/LorcanChinnock/shot/issues/568)) ([ad3471a](https://github.com/LorcanChinnock/shot/commit/ad3471a13ffec3d59c7fccf101e96e8699ec460d))
* **editor:** keep the selection through undo and redo ([#570](https://github.com/LorcanChinnock/shot/issues/570)) ([96c4cad](https://github.com/LorcanChinnock/shot/commit/96c4cad802bc5b538d716803c3c742e5504ff228))

## [0.7.0-beta.50](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.49...v0.7.0-beta.50) (2026-10-13)


### Bug Fixes

* **a11y:** expose BrutalSlider and the colour field as sliders, draw the marker whole ([#560](https://github.com/LorcanChinnock/shot/issues/560)) ([ef1c07a](https://github.com/LorcanChinnock/shot/commit/ef1c07af18e080ee49a40477a20bea0baa40f5dc)), closes [#548](https://github.com/LorcanChinnock/shot/issues/548) [#549](https://github.com/LorcanChinnock/shot/issues/549)
* **editor:** let tool keys pick a tool while the Layers list has focus ([#558](https://github.com/LorcanChinnock/shot/issues/558)) ([e41da22](https://github.com/LorcanChinnock/shot/commit/e41da22337dfd528b80afe3cc7f7fb9e5a38da42))
* **quick-access:** float a styled capture's pin without a frame of its own ([#556](https://github.com/LorcanChinnock/shot/issues/556)) ([d143829](https://github.com/LorcanChinnock/shot/commit/d143829d94a16fc1396d9b58756a3cd60d404540))
* **video-editor:** start a clip's name past the lane switches over it ([#559](https://github.com/LorcanChinnock/shot/issues/559)) ([e7cd5c6](https://github.com/LorcanChinnock/shot/commit/e7cd5c6095995995df8267361f7c046e26f25be3)), closes [#547](https://github.com/LorcanChinnock/shot/issues/547)

## [0.7.0-beta.49](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.48...v0.7.0-beta.49) (2026-10-13)


### Features

* **agents:** MCP zoom and shot crop ([#542](https://github.com/LorcanChinnock/shot/issues/542)) ([42ae59a](https://github.com/LorcanChinnock/shot/commit/42ae59aa2ef0ec477f6da2304c2020b05434cea5))
* **agents:** redact --detect and an MCP redact tool ([#543](https://github.com/LorcanChinnock/shot/issues/543)) ([5865499](https://github.com/LorcanChinnock/shot/commit/5865499528bfed108e60290a97961ec506636317))
* **build:** ship a universal build again so Shot runs on Intel Macs ([#526](https://github.com/LorcanChinnock/shot/issues/526)) ([296b40e](https://github.com/LorcanChinnock/shot/commit/296b40ee21a7cf6e5a760162f4070e39eeb51ac2))
* **capture:** Copy Text reads the text in an area and copies it ([#540](https://github.com/LorcanChinnock/shot/issues/540)) ([59b4552](https://github.com/LorcanChinnock/shot/commit/59b4552e1ed9c08097ffba587956e2d52bc14225))
* **editor:** crop mode with handles, uncrop, aspect presets and a Frame row ([#528](https://github.com/LorcanChinnock/shot/issues/528)) ([12fd8e2](https://github.com/LorcanChinnock/shot/commit/12fd8e2f5ebd2e60363686317155bd992d986d05))
* **editor:** drop Rounded Rectangle and round the corners of any shape ([#527](https://github.com/LorcanChinnock/shot/issues/527)) ([090b7a2](https://github.com/LorcanChinnock/shot/commit/090b7a20b16d7133ada54279ce207eab1584049d))
* **editor:** rename layers by double-clicking their label in the image and video editors ([#541](https://github.com/LorcanChinnock/shot/issues/541)) ([484486d](https://github.com/LorcanChinnock/shot/commit/484486d184db620463c2213f4a29c442e3e86cbe)), closes [#530](https://github.com/LorcanChinnock/shot/issues/530)
* **quick-access:** pin a screenshot above other windows ([#537](https://github.com/LorcanChinnock/shot/issues/537)) ([d445afd](https://github.com/LorcanChinnock/shot/commit/d445afda07363563d5cae83ba1fe768b5b50bbb9))
* **recording:** show clicks in recordings ([#535](https://github.com/LorcanChinnock/shot/issues/535)) ([1d839b3](https://github.com/LorcanChinnock/shot/commit/1d839b343540aa1a4f045de71ac4fa165439253c))


### Bug Fixes

* **a11y:** arrow keys for BrutalSlider and the colour field ([#539](https://github.com/LorcanChinnock/shot/issues/539)) ([2dd02c3](https://github.com/LorcanChinnock/shot/commit/2dd02c3ca55008242773f9a0be42d21078fee0f6))
* **a11y:** keyboard-only area and window capture in the overlay ([#525](https://github.com/LorcanChinnock/shot/issues/525)) ([060c04e](https://github.com/LorcanChinnock/shot/commit/060c04e4b4cedf344c250d50e16e8b71c5fc5e47))
* **a11y:** reopen opens Settings, label the gallery checkbox and tips ([#538](https://github.com/LorcanChinnock/shot/issues/538)) ([61d96d3](https://github.com/LorcanChinnock/shot/commit/61d96d3a7d433049b097e9a99fde1f76139ef01a))
* **agents:** cover the whole word when redact --detect hides text ([#546](https://github.com/LorcanChinnock/shot/issues/546)) ([29e8dd9](https://github.com/LorcanChinnock/shot/commit/29e8dd9a0aa31cd23cd035455c73c30c4391edb2))
* **capture:** stop crashing on every saved screenshot ([#545](https://github.com/LorcanChinnock/shot/issues/545)) ([2282f8b](https://github.com/LorcanChinnock/shot/commit/2282f8b9d7fc71ca86c80db2be9fc8068e568c30))
* **editor:** focus the canvas from the Frame row and align it with the layers ([#531](https://github.com/LorcanChinnock/shot/issues/531)) ([7ad7637](https://github.com/LorcanChinnock/shot/commit/7ad7637cca31285bb74f67ef3affcf42922a25d9))
* pin a styled Quick Access capture, name the style switch and colour sliders ([#552](https://github.com/LorcanChinnock/shot/issues/552)) ([9c0d663](https://github.com/LorcanChinnock/shot/commit/9c0d663c847482e2f17561f1efb94be8af34eaf6))
* **recording:** wait for a failed stream to stop; trash the original on video save ([#523](https://github.com/LorcanChinnock/shot/issues/523)) ([f361c8c](https://github.com/LorcanChinnock/shot/commit/f361c8cb05364a84c1d67386faad7a7d8d8bfa8e))


### Performance Improvements

* **gallery:** add a Gallery selection signpost interval ([#534](https://github.com/LorcanChinnock/shot/issues/534)) ([960aceb](https://github.com/LorcanChinnock/shot/commit/960acebe4fb5c6fc90da2cf5635ca23d38d1100d))

## [0.7.0-beta.48](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.47...v0.7.0-beta.48) (2026-10-13)


### Features

* **design:** a Brutal scroll bar for scrolling panels and menus ([#519](https://github.com/LorcanChinnock/shot/issues/519)) ([6a7238f](https://github.com/LorcanChinnock/shot/commit/6a7238f51aa1d1a5e5e4fd954ee5101fc8de59b5))


### Bug Fixes

* **capture:** handle capture name collisions, flag temporary saves ([#517](https://github.com/LorcanChinnock/shot/issues/517)) ([2c00b5a](https://github.com/LorcanChinnock/shot/commit/2c00b5aaa8e59ed70f693caef20b05b25d7ea9f4))
* **editor:** ask about unsaved changes before quitting ([#516](https://github.com/LorcanChinnock/shot/issues/516)) ([fe1d0c5](https://github.com/LorcanChinnock/shot/commit/fe1d0c5807a35ed656b30569ee12dd3b3cb7df2d))
* **gallery:** lint the double-tap pattern and document views in lazy collections ([#515](https://github.com/LorcanChinnock/shot/issues/515)) ([1a621e6](https://github.com/LorcanChinnock/shot/commit/1a621e620667915fc20ccb53b4a64de31215dc4d))
* **recording:** recover leftover recording segments instead of deleting them ([#518](https://github.com/LorcanChinnock/shot/issues/518)) ([830a47f](https://github.com/LorcanChinnock/shot/commit/830a47ff613301d307f512ad15111fcb005a9f2c))
* sync the strings catalog after the screenshot timer ([#513](https://github.com/LorcanChinnock/shot/issues/513)) ([d03565c](https://github.com/LorcanChinnock/shot/commit/d03565ca69b69239142ad0dc3eef0c7b22d09861)), closes [#512](https://github.com/LorcanChinnock/shot/issues/512)

## [0.7.0-beta.47](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.46...v0.7.0-beta.47) (2026-10-13)


### Features

* **capture:** capture the previous area again ([#508](https://github.com/LorcanChinnock/shot/issues/508)) ([aa62d40](https://github.com/LorcanChinnock/shot/commit/aa62d4039ce498147b2a04c8fb45f8459b8e4197))
* **capture:** take a full-screen screenshot after a countdown ([#509](https://github.com/LorcanChinnock/shot/issues/509)) ([925ebf7](https://github.com/LorcanChinnock/shot/commit/925ebf70e79cc7030a85328eb7ce2bd35153e3bb))
* **editor:** Shift and Option while resizing an annotation ([#506](https://github.com/LorcanChinnock/shot/issues/506)) ([8a4c428](https://github.com/LorcanChinnock/shot/commit/8a4c428e4ce9b622eff2d0502a44e892be345297))
* **settings:** give every sidebar section its own colour, refresh permissions on appear ([#503](https://github.com/LorcanChinnock/shot/issues/503)) ([0b142ef](https://github.com/LorcanChinnock/shot/commit/0b142effce8b728862f9cb93c560e4c898af1e1c))


### Bug Fixes

* **overlay:** don't activate Shot when a capture overlay or recording setup opens ([#504](https://github.com/LorcanChinnock/shot/issues/504)) ([eb8ede3](https://github.com/LorcanChinnock/shot/commit/eb8ede32a690cad9ffef27edc56d1a7cc223e5a3))
* **quick-access:** don't delete the capture on Save As, write captures atomically ([#502](https://github.com/LorcanChinnock/shot/issues/502)) ([ce953fd](https://github.com/LorcanChinnock/shot/commit/ce953fd13b0b1e3c572fe42da5f3a24e430c123c))


### Performance Improvements

* **gallery:** select on the first click and re-evaluate only the tiles that changed ([#505](https://github.com/LorcanChinnock/shot/issues/505)) ([4323166](https://github.com/LorcanChinnock/shot/commit/4323166760c0672b2f97cd8c647c75f8071a2884))

## [0.7.0-beta.46](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.45...v0.7.0-beta.46) (2026-10-12)


### Features

* add the layered project store and provenance ([#484](https://github.com/LorcanChinnock/shot/issues/484)) ([8b6863c](https://github.com/LorcanChinnock/shot/commit/8b6863ca437cd131367a5ce2b4fdb8ac3ec40189))
* **agents:** add shot latest, list, get and doctor ([#489](https://github.com/LorcanChinnock/shot/issues/489)) ([0b51908](https://github.com/LorcanChinnock/shot/commit/0b51908c15f8ad6a724abdeb082a6031909ea537))
* **agents:** compare two screenshots ([#485](https://github.com/LorcanChinnock/shot/issues/485)) ([734b743](https://github.com/LorcanChinnock/shot/commit/734b743f49ae0c4f7057d75dc366bd42a78d3b4b))
* **agents:** list windows and capture more precisely ([#486](https://github.com/LorcanChinnock/shot/issues/486)) ([ce46e3c](https://github.com/LorcanChinnock/shot/commit/ce46e3cc0b4abd2692f89f17b09008cb872ce816))
* **agents:** read text in captures ([#499](https://github.com/LorcanChinnock/shot/issues/499)) ([0cb5402](https://github.com/LorcanChinnock/shot/commit/0cb5402d3ad969be912a3b92099f9448556d1c97))
* **agents:** record while a command runs, with marks ([#487](https://github.com/LorcanChinnock/shot/issues/487)) ([4d4ff1f](https://github.com/LorcanChinnock/shot/commit/4d4ff1ffec272e5a8ed8cf35ceb01f2accdc8d56))
* **agents:** wait for your next capture ([#483](https://github.com/LorcanChinnock/shot/issues/483)) ([59ad6b7](https://github.com/LorcanChinnock/shot/commit/59ad6b79e8a87f77d28f0706360ed38b9f78b694))
* **i18n:** translate Shot into eight languages ([#490](https://github.com/LorcanChinnock/shot/issues/490)) ([ad06d72](https://github.com/LorcanChinnock/shot/commit/ad06d729f38f035efde8ccdea31f6648fd994939))
* recognise text in captures ([#482](https://github.com/LorcanChinnock/shot/issues/482)) ([2115218](https://github.com/LorcanChinnock/shot/commit/21152184be185e1096c887fd7b29dc777effa9c7))
* **settings:** show MCP setup only for the agents installed ([#495](https://github.com/LorcanChinnock/shot/issues/495)) ([8f97044](https://github.com/LorcanChinnock/shot/commit/8f97044944f3de162f717d46aa188cbb48b33102))

## [0.7.0-beta.45](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.44...v0.7.0-beta.45) (2026-10-12)


### Features

* make the app localizable ([#468](https://github.com/LorcanChinnock/shot/issues/468)) ([60c258e](https://github.com/LorcanChinnock/shot/commit/60c258e5cbbb9fcbb701f9568657803a0203d906))

## [0.7.0-beta.44](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.43...v0.7.0-beta.44) (2026-10-12)


### Features

* **agents:** put the command line above the MCP server and shorten the Agents page ([#438](https://github.com/LorcanChinnock/shot/issues/438)) ([e2b3a14](https://github.com/LorcanChinnock/shot/commit/e2b3a147fc2e62d43360963c93004d7a869fcb98))

## [0.7.0-beta.43](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.42...v0.7.0-beta.43) (2026-10-12)


### Features

* **agents:** install the shot command from Settings and add Shot to Claude Code for every project ([#434](https://github.com/LorcanChinnock/shot/issues/434)) ([2640e26](https://github.com/LorcanChinnock/shot/commit/2640e26fe8b084746da946af82c7e0b61f67396a))

## [0.7.0-beta.42](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.41...v0.7.0-beta.42) (2026-10-12)


### Features

* **agents:** mark the read-only MCP tools with readOnlyHint ([#422](https://github.com/LorcanChinnock/shot/issues/422)) ([a23445c](https://github.com/LorcanChinnock/shot/commit/a23445c034a590a42af21205c6cfe22c7bdb4ee2))


### Bug Fixes

* **agents:** accurate MCP tool descriptions and CLI help ([#408](https://github.com/LorcanChinnock/shot/issues/408)) ([20d868a](https://github.com/LorcanChinnock/shot/commit/20d868a7ecd7c93306d2d763890baeb438200a14))
* **agents:** build annotate's colour list from the palette ([#425](https://github.com/LorcanChinnock/shot/issues/425)) ([3408d66](https://github.com/LorcanChinnock/shot/commit/3408d66db6bbbd5d65201ed4714eaca1ca9aec0d))
* clearer error messages, tooltips and accessibility labels ([#407](https://github.com/LorcanChinnock/shot/issues/407)) ([d4a145b](https://github.com/LorcanChinnock/shot/commit/d4a145bf3adb5e9ea36e2a6052fcd88f418f9929))
* complete the cask's zap list, add a Gatekeeper caveat, point homepage at the site ([#424](https://github.com/LorcanChinnock/shot/issues/424)) ([7a02e2f](https://github.com/LorcanChinnock/shot/commit/7a02e2f349ca7eb0dd386a6d11e76aaa3e500c71))
* dim the hovered Quick Access card, keep keyframes off clip names, and reshoot the docs media ([#430](https://github.com/LorcanChinnock/shot/issues/430)) ([d199ef9](https://github.com/LorcanChinnock/shot/commit/d199ef9d007f56b2bb03243141e93d367dcc452e))
* **editor:** a Style icon that covers more than shadows ([#405](https://github.com/LorcanChinnock/shot/issues/405)) ([58a7f0a](https://github.com/LorcanChinnock/shot/commit/58a7f0ad8bdc4ab5bb50a05c71bde8adc8c4a2eb))
* **editor:** save a HEIC or TIFF's annotated version as .png ([#415](https://github.com/LorcanChinnock/shot/issues/415)) ([fb2cd12](https://github.com/LorcanChinnock/shot/commit/fb2cd12c9330e1da62da82827659cd3b48962c57))
* **editor:** say when new captures keep another saved style ([#423](https://github.com/LorcanChinnock/shot/issues/423)) ([730fe42](https://github.com/LorcanChinnock/shot/commit/730fe420637650d3a5cfe8e712dfaedd35d80c20))
* last "failed:" toasts, agent time limit and unknown settings section ([#418](https://github.com/LorcanChinnock/shot/issues/418)) ([1e9a190](https://github.com/LorcanChinnock/shot/commit/1e9a1902aa00384c814106d16bb6618eb777c948))
* **onboarding:** stop a second Grant from wiping a fresh grant ([#402](https://github.com/LorcanChinnock/shot/issues/402)) ([452a9ab](https://github.com/LorcanChinnock/shot/commit/452a9abbaffab4c49d5993bba373f88ab935cfb5))
* one name per setting, Return, Title Case buttons and action tooltips ([#419](https://github.com/LorcanChinnock/shot/issues/419)) ([1685887](https://github.com/LorcanChinnock/shot/commit/1685887676cb2380ad7c0261754c2cbdf99eaba6))
* **updates:** don't call a reinstall an update in the relaunch prompt ([#426](https://github.com/LorcanChinnock/shot/issues/426)) ([baf66e8](https://github.com/LorcanChinnock/shot/commit/baf66e87572947e49e95a56c04fed9b4590946dd))
* **updates:** offer a relaunch when Shot was replaced while running ([#400](https://github.com/LorcanChinnock/shot/issues/400)) ([97afcdf](https://github.com/LorcanChinnock/shot/commit/97afcdfc5e1f705493b5b0f5290c5181f22679d8))
* **video-editor:** keep the preview from going black when you annotate next to a cut ([#432](https://github.com/LorcanChinnock/shot/issues/432)) ([ad4e8c4](https://github.com/LorcanChinnock/shot/commit/ad4e8c41c0a2e0e057b042a152d0ca93b41f5e61))

## [0.7.0-beta.41](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.40...v0.7.0-beta.41) (2026-10-12)


### Features

* **onboarding:** a three-step welcome window for first launch ([#398](https://github.com/LorcanChinnock/shot/issues/398)) ([b8989a4](https://github.com/LorcanChinnock/shot/commit/b8989a4b0b19a9fc92a9f20f884e42e99103f057))

## [0.7.0-beta.40](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.39...v0.7.0-beta.40) (2026-10-11)


### Features

* **agents:** add a read-only MCP server for AI agents ([#385](https://github.com/LorcanChinnock/shot/issues/385)) ([f1d6c08](https://github.com/LorcanChinnock/shot/commit/f1d6c08eedb29a39521ac7af92d9de92a98913e5))
* **agents:** copy the capture path and write capture metadata for AI agents ([#384](https://github.com/LorcanChinnock/shot/issues/384)) ([2876f8c](https://github.com/LorcanChinnock/shot/commit/2876f8cb0ec7d7f682b4a0cab8bd403257df337c))
* **agents:** keep the capture record inside the image, and add a Copy Path shortcut ([#388](https://github.com/LorcanChinnock/shot/issues/388)) ([616130c](https://github.com/LorcanChinnock/shot/commit/616130c56dfa74b2b0fc3da1a97de83f3867642f)), closes [#355](https://github.com/LorcanChinnock/shot/issues/355)
* **agents:** let agents record a window and get its key frames ([#395](https://github.com/LorcanChinnock/shot/issues/395)) ([d8bc387](https://github.com/LorcanChinnock/shot/commit/d8bc387686cf9171e46a344201ca7721d2dc971e))
* **agents:** let agents screenshot a window through the running app ([#394](https://github.com/LorcanChinnock/shot/issues/394)) ([b626efa](https://github.com/LorcanChinnock/shot/commit/b626efaa2c0a5d41e39eaf23dbf1e486017d6cc9))
* **cli:** headless shot info, gif, trim, redact and annotate ([#390](https://github.com/LorcanChinnock/shot/issues/390)) ([0c1dd48](https://github.com/LorcanChinnock/shot/commit/0c1dd48f79e3bfd4dc9b6afdeb0dda1567977591)), closes [#355](https://github.com/LorcanChinnock/shot/issues/355)
* **cli:** pull key frames out of a recording for agents ([#391](https://github.com/LorcanChinnock/shot/issues/391)) ([470ab28](https://github.com/LorcanChinnock/shot/commit/470ab284e4b8c12f4f634c5ba1a5eb1d581d0d67)), closes [#355](https://github.com/LorcanChinnock/shot/issues/355)
* **editor:** reopen an annotated version with its marks still editable ([#389](https://github.com/LorcanChinnock/shot/issues/389)) ([02bdca5](https://github.com/LorcanChinnock/shot/commit/02bdca5d2269de52d4a3e9f3de2f9bd6dfd66ecd)), closes [#355](https://github.com/LorcanChinnock/shot/issues/355)

## [0.7.0-beta.39](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.38...v0.7.0-beta.39) (2026-10-11)


### Bug Fixes

* **editor:** end a colour-picker loupe left behind by a quit or crash ([#382](https://github.com/LorcanChinnock/shot/issues/382)) ([b6be48c](https://github.com/LorcanChinnock/shot/commit/b6be48c8b0043c0983f787f57f4c04c0ec766f50))

## [0.7.0-beta.38](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.37...v0.7.0-beta.38) (2026-10-11)


### Features

* add sponsorship links ([#375](https://github.com/LorcanChinnock/shot/issues/375)) ([4541e4e](https://github.com/LorcanChinnock/shot/commit/4541e4e3ce769a853598ba0909a01167e7385382))
* **editor:** add an eyedropper and a Pick Colour action ([#376](https://github.com/LorcanChinnock/shot/issues/376)) ([4cfb776](https://github.com/LorcanChinnock/shot/commit/4cfb7761d11a9432942f07c6e34b3e3fc8e2b57a))
* **editor:** pick the canvas background from colour swatches ([#378](https://github.com/LorcanChinnock/shot/issues/378)) ([cd0f0af](https://github.com/LorcanChinnock/shot/commit/cd0f0af7c2c7a6932f91a6a0b6c51797fdfbcc48))
* **recording:** support 120 fps recording on high-refresh displays ([#366](https://github.com/LorcanChinnock/shot/issues/366)) ([6fa6665](https://github.com/LorcanChinnock/shot/commit/6fa66651381d2bc0c09dabc8d26ee19f8e6b7d93))


### Bug Fixes

* behaviour nits flagged by the audit ([#363](https://github.com/LorcanChinnock/shot/issues/363)) ([86bea8c](https://github.com/LorcanChinnock/shot/commit/86bea8c5adf3a363261c7a0643added2d8796087))
* **editor:** draw the selection in the system accent colour in both editors ([#380](https://github.com/LorcanChinnock/shot/issues/380)) ([b3758bd](https://github.com/LorcanChinnock/shot/commit/b3758bd1ec52bb3e4ee6621732e743ff97ab4dae))
* **editor:** export high-resolution 60 fps projects as HEVC ([#372](https://github.com/LorcanChinnock/shot/issues/372)) ([a9db8f0](https://github.com/LorcanChinnock/shot/commit/a9db8f0eb158a816d3c7a1df9929a0bbf39e918d))


### Performance Improvements

* release render caches when the last editor closes and budget a marker frame ([#377](https://github.com/LorcanChinnock/shot/issues/377)) ([e43d714](https://github.com/LorcanChinnock/shot/commit/e43d714aeb6ea37298bbbda4bea0d84aef795783))
* **video-editor:** stop drawing frames a seek has cancelled ([#381](https://github.com/LorcanChinnock/shot/issues/381)) ([13cacd4](https://github.com/LorcanChinnock/shot/commit/13cacd450a258487e45060e74d996cca4ebb096f))

## [0.7.0-beta.37](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.36...v0.7.0-beta.37) (2026-10-10)


### Features

* **site:** sharper homepage media, a capture loop and numbered Open Anyway steps ([#356](https://github.com/LorcanChinnock/shot/issues/356)) ([6cd4e82](https://github.com/LorcanChinnock/shot/commit/6cd4e82fae9f41ddd7a5e035bc48cd03059c9303))


### Bug Fixes

* **site:** drop the changelog's empty "()" and bold its version links ([#346](https://github.com/LorcanChinnock/shot/issues/346)) ([430ab50](https://github.com/LorcanChinnock/shot/commit/430ab502ff086bdb8f09835bcb2b28f3d484d4c5))

## [0.7.0-beta.36](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.35...v0.7.0-beta.36) (2026-10-09)


### Bug Fixes

* **capture:** copy before saving, and share the after-capture decision with recordings ([#316](https://github.com/LorcanChinnock/shot/issues/316)) ([d248e83](https://github.com/LorcanChinnock/shot/commit/d248e838869859f40b7421542179e3b0ecc9cc70))
* **recording:** a recording-output failure leaves the stream capturing and joins the failed segment ([#325](https://github.com/LorcanChinnock/shot/issues/325)) ([ac69648](https://github.com/LorcanChinnock/shot/commit/ac69648c779e3af669243303cae927e437a91f29))
* **recording:** a stop during resume leaves a live stream with no session ([#308](https://github.com/LorcanChinnock/shot/issues/308)) ([8fb2c79](https://github.com/LorcanChinnock/shot/commit/8fb2c79b041e80e3500fa239dfaa2de9ca566b67))
* **recording:** AudioFileWriter failures produce a silent recording with no log or toast ([#326](https://github.com/LorcanChinnock/shot/issues/326)) ([65c8677](https://github.com/LorcanChinnock/shot/commit/65c86773f409c2d218bd28847d7fd5c8c834e478))
* **recording:** quitting mid-recording loses the recording; segments dir is never swept ([#328](https://github.com/LorcanChinnock/shot/issues/328)) ([c3b6fea](https://github.com/LorcanChinnock/shot/commit/c3b6fea2dc016cef45cca822cdfee9f522c19ab7))
* **settings:** shortcut recorder saves duplicate and reserved combos; many keys have no label ([#324](https://github.com/LorcanChinnock/shot/issues/324)) ([a2baa0a](https://github.com/LorcanChinnock/shot/commit/a2baa0a2b25b5487c550d187d66c1bdcfff19265))
* three swallowed errors (video save reload, waveform load, magnifier capture) ([#327](https://github.com/LorcanChinnock/shot/issues/327)) ([d89d933](https://github.com/LorcanChinnock/shot/commit/d89d9337f2abef8137418fcbdd70810b09146490))

## [0.7.0-beta.35](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.34...v0.7.0-beta.35) (2026-10-09)


### Features

* **style:** finish the style follow-ups from [#262](https://github.com/LorcanChinnock/shot/issues/262) ([#285](https://github.com/LorcanChinnock/shot/issues/285)) ([814c1d6](https://github.com/LorcanChinnock/shot/commit/814c1d614897c83fba6c11950ac5628507826962))

## [0.7.0-beta.34](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.33...v0.7.0-beta.34) (2026-10-09)


### Features

* **editor:** add a Style popover with shadows, hairline borders and rounded corners ([#275](https://github.com/LorcanChinnock/shot/issues/275)) ([e5b0404](https://github.com/LorcanChinnock/shot/commit/e5b0404321f6b0731222f3052c95465aea292545))
* **editor:** add solid and outline borders, annotation shadows and copy/paste style ([#281](https://github.com/LorcanChinnock/shot/issues/281)) ([b6372db](https://github.com/LorcanChinnock/shot/commit/b6372dba5fac989097a1fc164b563f311c1c2427))
* **editor:** add white to the default colours ([#280](https://github.com/LorcanChinnock/shot/issues/280)) ([f12b56e](https://github.com/LorcanChinnock/shot/commit/f12b56e95317e29beb086d36a6f458ef1dea15df))
* **editor:** use a screenshot's style for new captures ([#282](https://github.com/LorcanChinnock/shot/issues/282)) ([d97262b](https://github.com/LorcanChinnock/shot/commit/d97262b51b77072b08be255d15ff8d8dcfca6acb))
* **perf:** add performance budgets for the fast and idle paths ([#274](https://github.com/LorcanChinnock/shot/issues/274)) ([5f9e706](https://github.com/LorcanChinnock/shot/commit/5f9e7068d17f27b38f60c14fb5f5e6c314d99197))
* **recording:** start on one press, with the setup panel and countdown opt-in ([#273](https://github.com/LorcanChinnock/shot/issues/273)) ([9eeaad2](https://github.com/LorcanChinnock/shot/commit/9eeaad22f639368fa1bd48de6bec5265f62eb0dd))
* **video-editor:** style clips with shadows, borders and rounded corners ([#283](https://github.com/LorcanChinnock/shot/issues/283)) ([ea09f6d](https://github.com/LorcanChinnock/shot/commit/ea09f6db5f4100dbf21d3fb6704c10dec03e3a61))


### Bug Fixes

* **capture:** stop 20 quick captures from holding ~580 MB ([#278](https://github.com/LorcanChinnock/shot/issues/278)) ([b0afe96](https://github.com/LorcanChinnock/shot/commit/b0afe9650e2e8c9ff1a632cd729b5d0f66f1c6a5))

## [0.7.0-beta.33](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.32...v0.7.0-beta.33) (2026-10-08)


### ⚠ BREAKING CHANGES

* ship for Apple Silicon only, dropping Intel Macs ([#269](https://github.com/LorcanChinnock/shot/issues/269))

### Features

* ship for Apple Silicon only, dropping Intel Macs ([#269](https://github.com/LorcanChinnock/shot/issues/269)) ([fbb1afe](https://github.com/LorcanChinnock/shot/commit/fbb1afe30c2f05a6889ae64bcadd2549f643d89b))

## [0.7.0-beta.32](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.31...v0.7.0-beta.32) (2026-10-08)


### Features

* **menu:** remove the camera bubble toggle from the menu bar ([#266](https://github.com/LorcanChinnock/shot/issues/266)) ([82593cd](https://github.com/LorcanChinnock/shot/commit/82593cd33d361b3c011b0c6c0c789476d56e5cbe))

## [0.7.0-beta.31](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.30...v0.7.0-beta.31) (2026-10-08)


### Features

* **editor:** layers that respect order, pick-up reordering, timeline stacking and image import ([#257](https://github.com/LorcanChinnock/shot/issues/257)) ([3ba3f37](https://github.com/LorcanChinnock/shot/commit/3ba3f37453435dafb33c9ffff24234059546ded4))
* **editor:** let imported clips stack among annotation lanes ([#260](https://github.com/LorcanChinnock/shot/issues/260)) ([0fc142d](https://github.com/LorcanChinnock/shot/commit/0fc142df59de67955444d943282dc584b17fc414))

## [0.7.0-beta.30](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.29...v0.7.0-beta.30) (2026-10-08)


### Features

* **design:** animate and scale the glass window backdrop ([#253](https://github.com/LorcanChinnock/shot/issues/253)) ([61770dc](https://github.com/LorcanChinnock/shot/commit/61770dc22ddbc03ac37206747276c898ba5427fa))

## [0.7.0-beta.29](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.28...v0.7.0-beta.29) (2026-10-08)


### Features

* **editor:** layers panel for photo and video editors ([#251](https://github.com/LorcanChinnock/shot/issues/251)) ([cd936f6](https://github.com/LorcanChinnock/shot/commit/cd936f648015c50d8c02a2a50a1f064c57ab594e))

## [0.7.0-beta.28](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.27...v0.7.0-beta.28) (2026-10-08)


### Features

* **export:** cancel a running export ([#247](https://github.com/LorcanChinnock/shot/issues/247)) ([0b3bf10](https://github.com/LorcanChinnock/shot/commit/0b3bf105ea583d641b11a418278a0e13ae5ce995))


### Bug Fixes

* **export:** stream GIF frames to disk so memory stays flat ([#245](https://github.com/LorcanChinnock/shot/issues/245)) ([eee98f1](https://github.com/LorcanChinnock/shot/commit/eee98f17c555093eda95a4ba1b0eba4fcff751e1))
* **export:** update the GIF progress toast in place, once per percent ([#241](https://github.com/LorcanChinnock/shot/issues/241)) ([ce2a32c](https://github.com/LorcanChinnock/shot/commit/ce2a32c353551c5b99de8ee5fd8b39ff3f6a7848))
* **gallery:** bound thumbnail memory and stop decoding tiles scrolled past ([#239](https://github.com/LorcanChinnock/shot/issues/239)) ([5b701c9](https://github.com/LorcanChinnock/shot/commit/5b701c9ef6ceea10b2a25dd9b732c3ce2313c2ff))
* **ui:** make the glass backdrop static so closed windows stop using CPU ([#234](https://github.com/LorcanChinnock/shot/issues/234)) ([836e99c](https://github.com/LorcanChinnock/shot/commit/836e99cabff6d6bf083a7383c15f2f680896cfc6))


### Performance Improvements

* **capture:** stop redrawing the frozen screen on every pointer move ([#243](https://github.com/LorcanChinnock/shot/issues/243)) ([b28e14e](https://github.com/LorcanChinnock/shot/commit/b28e14ee4df96085a8137e89aa6fdf5bf1af3f86))
* **editor:** cache blurs, pixelates and soft spotlights between redraws ([#235](https://github.com/LorcanChinnock/shot/issues/235)) ([38b2c26](https://github.com/LorcanChinnock/shot/commit/38b2c26b8d85b12c1a268a1fcc5bf83289ba9ad8))
* **editor:** flatten and encode Save and Copy off the main thread ([#246](https://github.com/LorcanChinnock/shot/issues/246)) ([48c1162](https://github.com/LorcanChinnock/shot/commit/48c1162848de3a8655b97c5003ee29914362fdda))
* **editor:** skip padding re-layout when there's nothing to shrink ([#248](https://github.com/LorcanChinnock/shot/issues/248)) ([724fa62](https://github.com/LorcanChinnock/shot/commit/724fa622aa928a75811cd4c818a86cffd37a0cdd))
* **gallery:** group by date without per-item formatters and skip unchanged reloads ([#236](https://github.com/LorcanChinnock/shot/issues/236)) ([691da06](https://github.com/LorcanChinnock/shot/commit/691da068a94cc0db0211a17f2ec3b582b77665d3))
* **quick-access:** keep a 480 px thumbnail per card instead of the full capture ([#242](https://github.com/LorcanChinnock/shot/issues/242)) ([44b2700](https://github.com/LorcanChinnock/shot/commit/44b2700ac7b190c8dc04204330292f653fec1351))
* **shortcuts:** don't block launch waiting on activateSettings ([#244](https://github.com/LorcanChinnock/shot/issues/244)) ([27f7ebf](https://github.com/LorcanChinnock/shot/commit/27f7ebf1f8dec97c3121f820a76580adf0e917c4))
* **video-editor:** debounce and cache timeline thumbnails ([#240](https://github.com/LorcanChinnock/shot/issues/240)) ([9ab6187](https://github.com/LorcanChinnock/shot/commit/9ab6187fa218acc266b385d8217a6236c4464b18))
* **video-editor:** only the playhead redraws during playback ([#237](https://github.com/LorcanChinnock/shot/issues/237)) ([1d03ed8](https://github.com/LorcanChinnock/shot/commit/1d03ed873a63370a9d020f96c7ed74cd1769c38e))
* **video-editor:** reuse annotation overlays that don't change between frames ([#238](https://github.com/LorcanChinnock/shot/issues/238)) ([a3d6be3](https://github.com/LorcanChinnock/shot/commit/a3d6be3f493a1c8e9512c41f6627fd8ef3d90bdd))

## [0.7.0-beta.27](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.26...v0.7.0-beta.27) (2026-10-08)


### Bug Fixes

* **capture:** ratio-locked area selection tracks the pointer ([#215](https://github.com/LorcanChinnock/shot/issues/215)) ([2ede877](https://github.com/LorcanChinnock/shot/commit/2ede877570eca4f2941ebd6b025b9d45c2a6a72b))

## [0.7.0-beta.26](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.25...v0.7.0-beta.26) (2026-10-08)


### Features

* **capture:** aspect ratio presets for area selection ([#213](https://github.com/LorcanChinnock/shot/issues/213)) ([afede72](https://github.com/LorcanChinnock/shot/commit/afede72073fb1293498f1828532e8b3d9bbed187))

## [0.7.0-beta.25](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.24...v0.7.0-beta.25) (2026-10-07)


### Features

* **editor:** change the recording's own sound volume and keyframes ([#207](https://github.com/LorcanChinnock/shot/issues/207)) ([cfe9a8b](https://github.com/LorcanChinnock/shot/commit/cfe9a8bf32b4d6cfa2f3a53d951471f631057fc3))
* **recording:** magnifier in the record area overlay ([#202](https://github.com/LorcanChinnock/shot/issues/202)) ([4802b09](https://github.com/LorcanChinnock/shot/commit/4802b09e04fc97f9e2990c6d8e8ef6951d512896))
* **recording:** Record Window records the window itself ([#204](https://github.com/LorcanChinnock/shot/issues/204)) ([e96270e](https://github.com/LorcanChinnock/shot/commit/e96270e569e34e60656cbd936eb75897fbe444c2))
* **video:** lock, hide and mute buttons on track lanes ([#206](https://github.com/LorcanChinnock/shot/issues/206)) ([f6697e8](https://github.com/LorcanChinnock/shot/commit/f6697e8ad0f75cecd3c6a9addd9eac602c810efb))


### Bug Fixes

* **editor:** canvas handles and Inspector SCALE slider share one scale range ([#199](https://github.com/LorcanChinnock/shot/issues/199)) ([98d50ec](https://github.com/LorcanChinnock/shot/commit/98d50ec4edd4076219c3a49866ed714a956d1d36))
* **editor:** paste and duplicate keep fill, bend, alignment and corner radius ([#201](https://github.com/LorcanChinnock/shot/issues/201)) ([0694fd9](https://github.com/LorcanChinnock/shot/commit/0694fd90cb9744bce084cb41790b973610f9bda6))
* **recording:** follow Save to folder and Show Quick Access ([#209](https://github.com/LorcanChinnock/shot/issues/209)) ([66de74e](https://github.com/LorcanChinnock/shot/commit/66de74ee5308a083d5b86603fda3d101664b2cc4))
* **recording:** keep the camera bubble inside the recorded region ([#203](https://github.com/LorcanChinnock/shot/issues/203)) ([e9e8691](https://github.com/LorcanChinnock/shot/commit/e9e8691f427cdb26e453025c8fd266bb3cf0cfae))
* **recording:** mute silences only the microphone, not system audio ([#208](https://github.com/LorcanChinnock/shot/issues/208)) ([a70520a](https://github.com/LorcanChinnock/shot/commit/a70520adca124d221d72ad0ddca042c22297ac4b))
* **recording:** setup toggles apply to this recording only ([#211](https://github.com/LorcanChinnock/shot/issues/211)) ([30413f8](https://github.com/LorcanChinnock/shot/commit/30413f82d6f0dc18b28822eb79459f42da00099c))
* **recording:** toast when the area is too small for the camera bubble ([#200](https://github.com/LorcanChinnock/shot/issues/200)) ([3d2d6d9](https://github.com/LorcanChinnock/shot/commit/3d2d6d9bf2d6c07884019f87ef5a13cffc0aacda))
* **recording:** undo window before a discarded recording is deleted ([#205](https://github.com/LorcanChinnock/shot/issues/205)) ([178a6c9](https://github.com/LorcanChinnock/shot/commit/178a6c971b0242316f699e37f65056f532732406))

## [0.7.0-beta.24](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.23...v0.7.0-beta.24) (2026-10-07)


### Features

* **design:** custom brutal-styled dropdown to replace system menus ([#182](https://github.com/LorcanChinnock/shot/issues/182)) ([42ce4eb](https://github.com/LorcanChinnock/shot/commit/42ce4eba9f09af2b3113b55d2fc84ba2b6c15721))
* **design:** longer tooltip delay with warm-up ([#178](https://github.com/LorcanChinnock/shot/issues/178)) ([af7c929](https://github.com/LorcanChinnock/shot/commit/af7c9297c24361e931f4bac3d2ca0ec80744a238))
* **editor:** amount slider for blur and pixelate ([#185](https://github.com/LorcanChinnock/shot/issues/185)) ([559981d](https://github.com/LorcanChinnock/shot/commit/559981db71c19208dbb943a8a87fc7bb17c3f730))
* **editor:** corner-radius handles on rounded rectangles ([#175](https://github.com/LorcanChinnock/shot/issues/175)) ([d359038](https://github.com/LorcanChinnock/shot/commit/d35903802ba550331068041858c01fd18334d7e5))
* **editor:** hand tool (H) for panning, and middle-click drag to pan ([#177](https://github.com/LorcanChinnock/shot/issues/177)) ([183528c](https://github.com/LorcanChinnock/shot/commit/183528c071b2522d3f364dee5827901d87437d79))
* **editor:** highlighter becomes a freehand marker with colour and size (M) ([#183](https://github.com/LorcanChinnock/shot/issues/183)) ([e609e23](https://github.com/LorcanChinnock/shot/commit/e609e23170f1c29072c33b1ff59daf51f05fa2db))
* **editor:** one custom colour swatch per slot, drop recent colours ([#180](https://github.com/LorcanChinnock/shot/issues/180)) ([9b03fae](https://github.com/LorcanChinnock/shot/commit/9b03fae41fc087fc895c843f051710dbb9874e23))
* **editor:** optional soft edge for spotlights ([#184](https://github.com/LorcanChinnock/shot/issues/184)) ([e4edc54](https://github.com/LorcanChinnock/shot/commit/e4edc543e8ba1d8b37879ddf902011d7be9c33d3))
* **editor:** spotlight strength as a slider instead of three presets ([#179](https://github.com/LorcanChinnock/shot/issues/179)) ([05317fd](https://github.com/LorcanChinnock/shot/commit/05317fd38f0b5abb253129b8a6bcb15441355a37))
* **editor:** text alignment for text and sticky notes ([#176](https://github.com/LorcanChinnock/shot/issues/176)) ([8d3e2de](https://github.com/LorcanChinnock/shot/commit/8d3e2de87dd3f63ace2e038374d79f652b4348fc))
* **settings:** hidden party mode easter egg ([#181](https://github.com/LorcanChinnock/shot/issues/181)) ([2e42037](https://github.com/LorcanChinnock/shot/commit/2e4203723c609692305e06fbc74c830534f9e6c0))

## [0.7.0-beta.23](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.22...v0.7.0-beta.23) (2026-10-07)


### Features

* **editor:** keep the annotation just drawn selected so the toolbar can fix it ([#159](https://github.com/LorcanChinnock/shot/issues/159)) ([a9928e3](https://github.com/LorcanChinnock/shot/commit/a9928e38cfc48637c0202595963f2e2406474741))


### Bug Fixes

* **editor:** clicking the canvas while typing text only commits it ([#162](https://github.com/LorcanChinnock/shot/issues/162)) ([06d3767](https://github.com/LorcanChinnock/shot/commit/06d3767b0d24031d2f70ada0a24e618803a405ad))

## [0.7.0-beta.22](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.21...v0.7.0-beta.22) (2026-10-07)


### Features

* **recording:** show recording controls in the notch and add an exclude menu bar setting ([#156](https://github.com/LorcanChinnock/shot/issues/156)) ([ceb3005](https://github.com/LorcanChinnock/shot/commit/ceb3005fdc8e053b4e132f555a2b414fa554066b))

## [0.7.0-beta.21](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.20...v0.7.0-beta.21) (2026-10-07)


### Features

* **gallery:** add selection checkboxes and select/deselect all ([#154](https://github.com/LorcanChinnock/shot/issues/154)) ([c86b69c](https://github.com/LorcanChinnock/shot/commit/c86b69c50b39bf4522661879f7267a4e504f28cb))

## [0.7.0-beta.20](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.19...v0.7.0-beta.20) (2026-10-07)


### Features

* **app:** show the gallery as a section of one main window ([#146](https://github.com/LorcanChinnock/shot/issues/146)) ([151f989](https://github.com/LorcanChinnock/shot/commit/151f989b80e8e2697ce5b31035b895dd0aed8721))

## [0.7.0-beta.19](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.18...v0.7.0-beta.19) (2026-10-07)


### Features

* **editor:** shape and redact tools with options, spotlight styles, bendable lines, live text size ([#144](https://github.com/LorcanChinnock/shot/issues/144)) ([8a63b0e](https://github.com/LorcanChinnock/shot/commit/8a63b0e72610f1b0469041f5efd020e9a7ca8203))

## [0.7.0-beta.18](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.17...v0.7.0-beta.18) (2026-10-07)


### Features

* **editor:** show tool options in context, explain tools on hover, remove auto-redact ([#142](https://github.com/LorcanChinnock/shot/issues/142)) ([54bc6aa](https://github.com/LorcanChinnock/shot/commit/54bc6aaccee6066a7fb8aa33c95f062dbc17c662))

## [0.7.0-beta.17](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.16...v0.7.0-beta.17) (2026-10-07)


### Bug Fixes

* **ui:** drop hard shadows and thin outlines on image and video previews ([#140](https://github.com/LorcanChinnock/shot/issues/140)) ([1ecbd62](https://github.com/LorcanChinnock/shot/commit/1ecbd62c94ebccd56ea801cc636639cb78ca264c))

## [0.7.0-beta.16](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.15...v0.7.0-beta.16) (2026-10-07)


### Bug Fixes

* **ui:** convert zoom to CGFloat explicitly so CI's Xcode compiles TracksView ([#138](https://github.com/LorcanChinnock/shot/issues/138)) ([32c8c99](https://github.com/LorcanChinnock/shot/commit/32c8c99519c45d2d6636775a6ff5e35ce9d72ed2))

## [0.7.0-beta.15](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.14...v0.7.0-beta.15) (2026-10-07)


### Bug Fixes

* **ui:** hide the clip inspector by default and fill its empty state ([#135](https://github.com/LorcanChinnock/shot/issues/135)) ([114113a](https://github.com/LorcanChinnock/shot/commit/114113a78f3b1bf1011c78c06899a99919db3197))
* **ui:** keep trim handles under the pointer and show trimmed footage greyed ([#137](https://github.com/LorcanChinnock/shot/issues/137)) ([f62ed9d](https://github.com/LorcanChinnock/shot/commit/f62ed9d56d8a928a3cbdf3c2828af8c885deefe4))

## [0.7.0-beta.14](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.13...v0.7.0-beta.14) (2026-10-07)


### Bug Fixes

* **ui:** host SwiftUI below each panel's content view to stop the layout crash after capture ([#133](https://github.com/LorcanChinnock/shot/issues/133)) ([a4e0fae](https://github.com/LorcanChinnock/shot/commit/a4e0faee11ef533c5576a94f0acac35bd285db50))

## [0.7.0-beta.13](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.12...v0.7.0-beta.13) (2026-10-07)


### Bug Fixes

* **ui:** stop SwiftUI managing window size limits to avoid layout crash after capture ([#127](https://github.com/LorcanChinnock/shot/issues/127)) ([88befe8](https://github.com/LorcanChinnock/shot/commit/88befe8a2ee3b669d32c1a18894f026b27d9d61c))

## [0.7.0-beta.12](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.11...v0.7.0-beta.12) (2026-10-07)


### Bug Fixes

* UX/QA sweep findings ([#110](https://github.com/LorcanChinnock/shot/issues/110)-[#121](https://github.com/LorcanChinnock/shot/issues/121), [#123](https://github.com/LorcanChinnock/shot/issues/123)) ([#125](https://github.com/LorcanChinnock/shot/issues/125)) ([916c1fe](https://github.com/LorcanChinnock/shot/commit/916c1fed879fdacf6abf28a113d12a939c45ab9e))

## [0.7.0-beta.11](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.10...v0.7.0-beta.11) (2026-10-06)


### Bug Fixes

* **editor:** align the play button, keep the preview usable on short screens, fix GIF timing; add ux-qa skill ([#107](https://github.com/LorcanChinnock/shot/issues/107)) ([9f32268](https://github.com/LorcanChinnock/shot/commit/9f322683d07066b69db810980709753aa92d0ff1))

## [0.7.0-beta.10](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.9...v0.7.0-beta.10) (2026-10-06)


### Bug Fixes

* **ui:** honour system double-click title bar action on glass windows ([#105](https://github.com/LorcanChinnock/shot/issues/105)) ([1255f53](https://github.com/LorcanChinnock/shot/commit/1255f53d26ee1c6c84f2a0c17e4b0913b238c078))

## [0.7.0-beta.9](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.8...v0.7.0-beta.9) (2026-10-06)


### Features

* **editor:** multi-track video timeline with imports, annotations and keyframes ([#103](https://github.com/LorcanChinnock/shot/issues/103)) ([67fc9dd](https://github.com/LorcanChinnock/shot/commit/67fc9dd5948ba50df6729c8be1a862688c7e84ae))

## [0.7.0-beta.8](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.7...v0.7.0-beta.8) (2026-10-06)


### Features

* **gallery:** browse, search and edit every capture in one window ([#102](https://github.com/LorcanChinnock/shot/issues/102)) ([9ecf97e](https://github.com/LorcanChinnock/shot/commit/9ecf97e50cf802960be1afe29ff7466c582cfb15))


### Bug Fixes

* **ui:** only the title strip drags glass windows ([#99](https://github.com/LorcanChinnock/shot/issues/99)) ([21c67c2](https://github.com/LorcanChinnock/shot/commit/21c67c27e5dc16601ced4bfa9b8a2f83cd9254a9))

## [0.7.0-beta.7](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.6...v0.7.0-beta.7) (2026-10-06)


### Features

* **editor:** live canvas, standard zoom and drawing modifiers ([#96](https://github.com/LorcanChinnock/shot/issues/96)) ([55151e1](https://github.com/LorcanChinnock/shot/commit/55151e183422a203977ee015355ae2d01840b932))

## [0.7.0-beta.6](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.5...v0.7.0-beta.6) (2026-10-06)


### Features

* **ui:** animate quick access in and out, drift the backdrop colours ([#93](https://github.com/LorcanChinnock/shot/issues/93)) ([88bf138](https://github.com/LorcanChinnock/shot/commit/88bf138e7fb910c802093edd99bd53c15db9d891))


### Bug Fixes

* **ui:** use circular corners so borders have no stray steps ([#92](https://github.com/LorcanChinnock/shot/issues/92)) ([16add21](https://github.com/LorcanChinnock/shot/commit/16add21cc66026ad83713b191d936b44cb694e8e))

## [0.7.0-beta.5](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.4...v0.7.0-beta.5) (2026-10-06)


### Features

* **editor:** drag an arrow's midpoint to bend it ([#90](https://github.com/LorcanChinnock/shot/issues/90)) ([c9fa6eb](https://github.com/LorcanChinnock/shot/commit/c9fa6ebe53331f82e16029eb59e4545dd2519b0b))
* **editor:** live note colour, canvas retracts, standard zoom and drawing modifiers ([#88](https://github.com/LorcanChinnock/shot/issues/88)) ([42144b4](https://github.com/LorcanChinnock/shot/commit/42144b4b7df576b2f7f840e161d05c77cd47a5c9))

## [0.7.0-beta.4](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.3...v0.7.0-beta.4) (2026-10-06)


### Bug Fixes

* **quick-access:** letterbox extreme-aspect thumbnails instead of zooming ([#86](https://github.com/LorcanChinnock/shot/issues/86)) ([7ab9c90](https://github.com/LorcanChinnock/shot/commit/7ab9c90388e61d9f38a6ec83d5635eade06a6934))

## [0.7.0-beta.3](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.2...v0.7.0-beta.3) (2026-10-06)


### Bug Fixes

* mark each published release as latest ([#84](https://github.com/LorcanChinnock/shot/issues/84)) ([9a325fd](https://github.com/LorcanChinnock/shot/commit/9a325fd36b73fe3890fd4b455d70decbec17edaa))

## [0.7.0-beta.2](https://github.com/LorcanChinnock/shot/compare/v0.7.0-beta.1...v0.7.0-beta.2) (2026-10-06)


### Bug Fixes

* drop release-as now that 0.7.0-beta.1 is out ([#81](https://github.com/LorcanChinnock/shot/issues/81)) ([1026d79](https://github.com/LorcanChinnock/shot/commit/1026d79b60aed05155102abcbf9023c8e16a302a))
* keep the beta suffix when release-please bumps the version ([#83](https://github.com/LorcanChinnock/shot/issues/83)) ([1ad398d](https://github.com/LorcanChinnock/shot/commit/1ad398d9b6b9e733f5b0a142fd803c95e9b51dc9))

## [0.7.0-beta.1](https://github.com/LorcanChinnock/shot/compare/v0.6.3...v0.7.0-beta.1) (2026-10-06)


### Features

* tag the app, README and releases as beta ([#78](https://github.com/LorcanChinnock/shot/issues/78)) ([36c0587](https://github.com/LorcanChinnock/shot/commit/36c05878c990c5ba0b1ac63540ed890567d31132))


### Bug Fixes

* start the beta series at 0.7.0-beta.1 ([#80](https://github.com/LorcanChinnock/shot/issues/80)) ([d3c8645](https://github.com/LorcanChinnock/shot/commit/d3c8645b1128aac364805439483b47f5d3bee24e))

## [0.6.3](https://github.com/LorcanChinnock/shot/compare/v0.6.2...v0.6.3) (2026-10-06)


### Bug Fixes

* **ui:** keep the glass fill off the border's outer edge ([#76](https://github.com/LorcanChinnock/shot/issues/76)) ([b0bfd7f](https://github.com/LorcanChinnock/shot/commit/b0bfd7f6afdc9a4b3331b3160cf27f0881a0b8f2))

## [0.6.2](https://github.com/LorcanChinnock/shot/compare/v0.6.1...v0.6.2) (2026-10-06)


### Bug Fixes

* **editor:** in-app custom colour picker, no shadow seam ([#74](https://github.com/LorcanChinnock/shot/issues/74)) ([bc30b94](https://github.com/LorcanChinnock/shot/commit/bc30b944791b7d7cc067a5b02a012b2e21e23e20))

## [0.6.1](https://github.com/LorcanChinnock/shot/compare/v0.6.0...v0.6.1) (2026-10-06)


### Bug Fixes

* repair the editor build and tests broken on main by [#69](https://github.com/LorcanChinnock/shot/issues/69) ([#72](https://github.com/LorcanChinnock/shot/issues/72)) ([13e172a](https://github.com/LorcanChinnock/shot/commit/13e172a950899487183a19a92426e3536ece95c8))
* **ui:** sweep the hard shadow so its corners join the border ([#71](https://github.com/LorcanChinnock/shot/issues/71)) ([067ef57](https://github.com/LorcanChinnock/shot/commit/067ef5791832b06905c0cc73cc7289347261806b))

## [0.6.0](https://github.com/LorcanChinnock/shot/compare/v0.5.3...v0.6.0) (2026-10-06)


### Features

* **editor:** fill rectangles and ellipses, custom colours with recents ([#69](https://github.com/LorcanChinnock/shot/issues/69)) ([fd06635](https://github.com/LorcanChinnock/shot/commit/fd06635e13c6b63d269e37459db66c304788b09d))

## [0.5.3](https://github.com/LorcanChinnock/shot/compare/v0.5.2...v0.5.3) (2026-10-06)


### Bug Fixes

* **editor:** include text being typed in copy/save; save as new versions ([#67](https://github.com/LorcanChinnock/shot/issues/67)) ([225a61d](https://github.com/LorcanChinnock/shot/commit/225a61da19d0f91e6de62f7c5613b82bc5c59dc2))

## [0.5.2](https://github.com/LorcanChinnock/shot/compare/v0.5.1...v0.5.2) (2026-10-06)


### Bug Fixes

* **ui:** clean up window border, card shadows and sidebar icons ([#65](https://github.com/LorcanChinnock/shot/issues/65)) ([c8872ed](https://github.com/LorcanChinnock/shot/commit/c8872edcceeb5decd014bbaa50eb981f0edf5129))

## [0.5.1](https://github.com/LorcanChinnock/shot/compare/v0.5.0...v0.5.1) (2026-10-05)


### Bug Fixes

* **release:** keep the release a draft until its assets are attached ([#63](https://github.com/LorcanChinnock/shot/issues/63)) ([b748cfe](https://github.com/LorcanChinnock/shot/commit/b748cfe5ae7689d8afa52d50759a7eb0313b80bd))

## [0.5.0](https://github.com/LorcanChinnock/shot/compare/v0.4.0...v0.5.0) (2026-10-05)


### Features

* **recording:** copy recordings to the clipboard ([#62](https://github.com/LorcanChinnock/shot/issues/62)) ([49d83ee](https://github.com/LorcanChinnock/shot/commit/49d83ee5adbb30ec4979870ab410760f8f4e8341))
* **recording:** mic meter, mute, and mic/camera pickers with previews ([#60](https://github.com/LorcanChinnock/shot/issues/60)) ([0eb7776](https://github.com/LorcanChinnock/shot/commit/0eb7776c97b26f2455f88e3642aa1c1e60bf0823))

## [0.4.0](https://github.com/LorcanChinnock/shot/compare/v0.3.0...v0.4.0) (2026-10-05)


### Features

* **icon:** redraw the app icon in the modern macOS style ([#54](https://github.com/LorcanChinnock/shot/issues/54)) ([a945601](https://github.com/LorcanChinnock/shot/commit/a945601f51663b9cc24b8ffb795b0de6b87cdc0f))


### Bug Fixes

* **hotkeys:** give the macOS screenshot keys back when Shot quits ([#50](https://github.com/LorcanChinnock/shot/issues/50)) ([b6bf679](https://github.com/LorcanChinnock/shot/commit/b6bf6791ff171f1c14421d155d61f04965234608))

## [0.3.0](https://github.com/LorcanChinnock/shot/compare/v0.2.0...v0.3.0) (2026-10-04)


### Features

* **app:** show Shot in the Dock and ⌘-Tab while a window is open ([#29](https://github.com/LorcanChinnock/shot/issues/29)) ([b2a489e](https://github.com/LorcanChinnock/shot/commit/b2a489e75f74b6884e9be7069de4c4033318ace3))
* **app:** show Shot in the Dock and ⌘-Tab while a window is open ([#31](https://github.com/LorcanChinnock/shot/issues/31)) ([83dee13](https://github.com/LorcanChinnock/shot/commit/83dee132e8c0a3ed410f2007912f46dc01429c7a))
* **editor:** add a blur tool and auto-redact ([#39](https://github.com/LorcanChinnock/shot/issues/39)) ([0c4f2ef](https://github.com/LorcanChinnock/shot/commit/0c4f2efadc61766ebb5b39f2784a3148b75b7bba))
* **editor:** add a freehand pen tool ([#42](https://github.com/LorcanChinnock/shot/issues/42)) ([4aed772](https://github.com/LorcanChinnock/shot/commit/4aed772cc70bb82d1aea01573199cf00c195580c))
* **editor:** add a spotlight tool ([#41](https://github.com/LorcanChinnock/shot/issues/41)) ([599cae3](https://github.com/LorcanChinnock/shot/commit/599cae34979c878f32ada9eb81a6c4240a6be01c))
* **editor:** add sticky notes ([#35](https://github.com/LorcanChinnock/shot/issues/35)) ([cd6d4aa](https://github.com/LorcanChinnock/shot/commit/cd6d4aa2268e800e9c0df3023875ea9c894e813f))
* **editor:** combine images on one canvas ([#46](https://github.com/LorcanChinnock/shot/issues/46)) ([33ab823](https://github.com/LorcanChinnock/shot/commit/33ab8231d0daeebfadf91caeb385987c84adad58))
* **editor:** copy, paste, duplicate and nudge annotations ([#40](https://github.com/LorcanChinnock/shot/issues/40)) ([4dd7a97](https://github.com/LorcanChinnock/shot/commit/4dd7a97e35248a040adde026752a9b203f1fe3c1))
* **editor:** let annotations extend beyond the screenshot ([#33](https://github.com/LorcanChinnock/shot/issues/33)) ([8cf6c2b](https://github.com/LorcanChinnock/shot/commit/8cf6c2b73c87b528f4f40a5e2edf95f70fcc6a7c))
* **editor:** remember the last tool, colour and width ([#44](https://github.com/LorcanChinnock/shot/issues/44)) ([ae15ee8](https://github.com/LorcanChinnock/shot/commit/ae15ee8070e2b973b12024c7eb78c58ef092c552))
* **editor:** resize, recolour and re-edit placed annotations ([#37](https://github.com/LorcanChinnock/shot/issues/37)) ([6ff9960](https://github.com/LorcanChinnock/shot/commit/6ff9960608cac5de9c209ea7c53d7d9c7ae5231c))
* **editor:** zoom and pan the canvas ([#43](https://github.com/LorcanChinnock/shot/issues/43)) ([d9aaa50](https://github.com/LorcanChinnock/shot/commit/d9aaa505c2dbc317be93d79e5e7052eed0f11c10))
* **hotkeys:** take over the macOS screenshot keys by default ([#11](https://github.com/LorcanChinnock/shot/issues/11)) ([d126f94](https://github.com/LorcanChinnock/shot/commit/d126f940a83a9485129d5dbcbfb8376d1b23749f))
* **video:** cut sections out of a recording ([#38](https://github.com/LorcanChinnock/shot/issues/38)) ([ae23269](https://github.com/LorcanChinnock/shot/commit/ae232692837d528b701e4df3d317ec81ee9f97dc))
* **video:** export options for MP4 and GIF ([#36](https://github.com/LorcanChinnock/shot/issues/36)) ([1f55e10](https://github.com/LorcanChinnock/shot/commit/1f55e10e6ceb6318d1fe2f2f76bbbd429872e5c5))
* **video:** trim recordings in a video editor ([#34](https://github.com/LorcanChinnock/shot/issues/34)) ([1cb8a90](https://github.com/LorcanChinnock/shot/commit/1cb8a902e0c3f25bb2747e32358d8894683cbe9e))


### Bug Fixes

* **app:** close any Shot window with ⌘W ([#45](https://github.com/LorcanChinnock/shot/issues/45)) ([7a27bcd](https://github.com/LorcanChinnock/shot/commit/7a27bcd0f46de0d5e21d7f0d3d2d509c18f40b08))
* **quick-access:** slide cards in from the right in the bottom-right corner ([#28](https://github.com/LorcanChinnock/shot/issues/28)) ([fcdc8ef](https://github.com/LorcanChinnock/shot/commit/fcdc8efa898002adc89e91ea4b3d5078e53d58f0))
* **settings:** show the GIF settings Quick Access actually uses ([#48](https://github.com/LorcanChinnock/shot/issues/48)) ([2d8e097](https://github.com/LorcanChinnock/shot/commit/2d8e09759d5fa3cf082fdce79d43a3e2a6acffe6))

## [0.2.0](https://github.com/LorcanChinnock/shot/compare/v0.1.0...v0.2.0) (2026-10-04)


### Features

* **update:** update Shot automatically with Sparkle ([#9](https://github.com/LorcanChinnock/shot/issues/9)) ([22e7d29](https://github.com/LorcanChinnock/shot/commit/22e7d297c1b8bd97153e946d41df3b23c85e14d9))


### Bug Fixes

* **build:** ship a universal binary that runs on Intel Macs ([#4](https://github.com/LorcanChinnock/shot/issues/4)) ([7fe227d](https://github.com/LorcanChinnock/shot/commit/7fe227d9b21d57a084947cb48ba30c40cea44a6e))
* **capture:** move text capture off the number row and label its overlay ([#8](https://github.com/LorcanChinnock/shot/issues/8)) ([3554d87](https://github.com/LorcanChinnock/shot/commit/3554d87bac2fa0bef9eee6160c01fc353e17bb00))
* **quick-access:** close stacked cards after hover instead of pausing forever ([#7](https://github.com/LorcanChinnock/shot/issues/7)) ([359d1f8](https://github.com/LorcanChinnock/shot/commit/359d1f86bb4d40fa25b16d4c2f4b42908baefb3e))

## 0.1.0 (2026-10-03)

First public release.
