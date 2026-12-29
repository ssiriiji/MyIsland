import IslandCore
import SwiftUI

/// Turns weather on and picks the city.
struct WeatherSettings: View {
    @AppStorage(SettingsKey.weather) private var isOn = true
    @AppStorage(SettingsKey.city) private var storedCity = ""
    @State private var query = ""
    @State private var results: [City] = []
    @State private var message: String?

    var body: some View {
        Section {
            Toggle("แสดงสภาพอากาศ", isOn: $isOn)
            if isOn {
                Picker("จังหวัด", selection: cityID) {
                    if city == nil { Text("เลือกจังหวัด…").tag(Int?.none) }
                    // A place found by searching isn't in the list, so it gets its own row.
                    if let city, !ThaiProvinces.all.contains(where: { $0.id == city.id }) {
                        Text(city.fullName).tag(Int?.some(city.id))
                        Divider()
                    }
                    ForEach(ThaiProvinces.all) { Text($0.name).tag(Int?.some($0.id)) }
                }
                LabeledContent("หรือค้นหาเมืองอื่น") {
                    TextField("ค้นหาเมืองอื่น", text: $query, prompt: Text("พิมพ์ชื่อเมือง"))
                        .labelsHidden()
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 200)
                }
                ForEach(results) { result in
                    Button {
                        storedCity = result.stored
                        query = ""
                    } label: {
                        Label(result.fullName, systemImage: "mappin.circle")
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
                if let message { Text(message).foregroundStyle(.secondary) }
            }
        } footer: {
            if isOn {
                if AppleWeather.isAvailable {
                    Text("ข้อมูลจาก  Weather ตามตำแหน่งโดยประมาณของคุณ ไม่มีการส่งข้อมูลอื่นไปกับคำขอนั้น จังหวัดที่เลือกใช้แทนเมื่อไม่ได้อนุญาตตำแหน่ง การค้นหาเมืองอื่นใช้ Open-Meteo.com")
                    Link("แหล่งข้อมูลและข้อกำหนด", destination: URL(string: "https://weatherkit.apple.com/legal-attribution.html")!)
                } else {
                    Text("ข้อมูลจาก Open-Meteo.com ซึ่งจะได้รับชื่อเมืองที่ค้นหาและพิกัดของเมืองที่เลือก")
                }
            }
        }
        .task(id: query) { await search() }
    }

    private var city: City? { City(stored: storedCity) }

    private var cityID: Binding<Int?> {
        Binding(get: { city?.id }, set: { id in
            if let province = ThaiProvinces.all.first(where: { $0.id == id }) { storedCity = province.stored }
        })
    }

    /// Runs shortly after typing stops. Typing again cancels it.
    private func search() async {
        results = []
        message = nil
        let name = query.trimmingCharacters(in: .whitespaces)
        guard name.count >= 2 else { return }
        do {
            try await Task.sleep(for: .milliseconds(400))
            let found = try await WeatherService.search(name)
            guard !Task.isCancelled else { return }
            results = found
            if found.isEmpty { message = "ไม่พบเมืองนี้ ลองพิมพ์ชื่อเต็มหรือภาษาอังกฤษ" }
        } catch {
            if !Task.isCancelled { message = "ค้นหาไม่สำเร็จ ตรวจสอบอินเทอร์เน็ตแล้วลองใหม่" }
        }
    }
}
