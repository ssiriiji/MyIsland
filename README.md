# MyIsland

Dynamic Island สำหรับ Mac ที่ทำมาเพื่อคนไทย ชี้ที่รอยบากแล้วเกาะจะขยายออกมา

*A Dynamic Island for the Mac's notch, with a Thai interface. Free and open source (MIT).*

![หน้าหลัก](docs/home.png)
![หน้าสื่อ](docs/media.png)

## ทำอะไรได้
- **หน้าหลัก:** เพลง วันที่กับกิจกรรมจากปฏิทิน อากาศ แบตเตอรี่ และปุ่มไม่ให้เครื่องหลับ
- **สื่อ:** ควบคุม Apple Music และ Spotify เลื่อนเวลา ปรับเสียง และเนื้อเพลงตามเวลา (ปิดไว้ เปิดได้ในตั้งค่า)
- **ไฟล์:** ดาวน์โหลดและภาพแคปล่าสุด ลากไปใช้ได้เลย
- **พักไฟล์:** ลากไฟล์มาพักไว้ รวมเป็น ZIP หรือส่งด้วย AirDrop
- **คลิปบอร์ด:** ประวัติสิ่งที่คัดลอก (ปิดไว้ เปิดได้ในตั้งค่า)
- **AI:** สถานะและโควตาที่เหลือของ Claude Code และ Codex
- **อื่น ๆ:** จับเวลา แจ้งเตือนแบตเตอรี่และเสียง ใช้ด้วยคีย์บอร์ดได้ และเลือกธีมได้ รวมถึง Liquid Glass

## ต้องใช้
- macOS 26 ขึ้นไป
- Xcode 26 ขึ้นไป สำหรับ build เอง

## ติดตั้งจากโค้ด
```sh
git clone https://github.com/ssiriiji/MyIsland.git
cd MyIsland
xcodebuild -project MyIsland.xcodeproj -scheme MyIsland -configuration Release \
  -derivedDataPath build CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= build
ditto build/Build/Products/Release/MyIsland.app /Applications/MyIsland.app
open /Applications/MyIsland.app
```
build แบบนี้ไม่ต้องมีบัญชี Apple Developer แต่ macOS อาจถามสิทธิ์ใหม่ทุกครั้งที่ build ใหม่

รันเทสต์: `swift test --package-path Packages/IslandKit`

## ความเป็นส่วนตัว
ไม่มีบัญชี ไม่มีการเก็บสถิติ และไม่มีเซิร์ฟเวอร์ของเรา แอปต่ออินเทอร์เน็ตแค่สามเรื่อง และปิดได้ทุกเรื่อง
- **อากาศ:** ส่งพิกัดของเมืองที่คุณเลือก และชื่อเมืองที่ค้นหา ไปที่ Open-Meteo ไม่ส่งตำแหน่งเครื่อง
- **เนื้อเพลง:** ถ้าเปิดไว้ จะส่งชื่อเพลงและศิลปินไปค้นที่ LRCLIB
- **ปกเพลง:** ตอนเล่นเพลงใน Spotify จะโหลดปกจากเซิร์ฟเวอร์ของ Spotify

ประวัติคลิปบอร์ดอยู่ในหน่วยความจำ บันทึกลงเครื่องเฉพาะที่ปักหมุด และข้ามรายการที่แอปรหัสผ่านทำเครื่องหมายไว้ กิจกรรมในปฏิทินอ่านอย่างเดียวและไม่บันทึก ส่วนสถานะ AI เก็บแค่ชื่อเหตุการณ์ session โฟลเดอร์ เวลา และเปอร์เซ็นต์โควตา ไม่เก็บ prompt หรือคำสั่ง

## ข้อควรรู้
- ใช้ private API ของ macOS (SkyLight) ให้เกาะอยู่นิ่งตอนปัดเปลี่ยนจอ และแสดงบนหน้าล็อกจอ (ปิดไว้) ถ้า macOS รุ่นใหม่ตัดออก สองส่วนนี้จะหยุดทำงาน แต่ส่วนอื่นยังใช้ได้
- จึงขึ้น Mac App Store ไม่ได้

## ที่มาและเครดิต
- ข้อมูลอากาศจาก [Open-Meteo](https://open-meteo.com) (CC BY 4.0) บริการฟรีใช้ได้เฉพาะที่ไม่ใช่เชิงพาณิชย์
- พิกัดจังหวัดจาก [GeoNames](https://www.geonames.org) (CC BY 4.0)
- เนื้อเพลงจาก [LRCLIB](https://lrclib.net) ลิขสิทธิ์เป็นของเจ้าของเพลง

ไม่เกี่ยวข้องกับ Apple, Anthropic หรือ OpenAI

## สัญญาอนุญาต
[MIT](LICENSE)
