// Demo scenario: a fictional Turkish textile factory. Every document id starts
// with "demo_" and every code with "DEMO-", so demo records are recognisable in
// the Console and in the app. Values follow docs/04-database-design.md.
// `by` / `reporter` / `tech` name an account key from accounts.local.json.
export const DEMO_PREFIX = 'demo_';

export const ACCOUNTS = {
  manager: 'maintenance_manager',
  technician1: 'technician',
  technician2: 'technician',
  technician3: 'technician',
  operator1: 'operator',
  operator2: 'operator',
  operator3: 'operator',
};

const F = 'demo_factory';
export const factories = {
  [F]: { name: 'Anadolu Tekstil (Demo)', code: 'DEMO-FAB', address: 'Organize Sanayi Bölgesi, Denizli', timezone: 'Europe/Istanbul' },
};

export const departments = {
  demo_dep_iplik: { name: 'İplik Bölümü', code: 'DEMO-BLM-IPL', factoryId: F },
  demo_dep_dokuma: { name: 'Dokuma Bölümü', code: 'DEMO-BLM-DOK', factoryId: F },
  demo_dep_boya: { name: 'Boya ve Terbiye Bölümü', code: 'DEMO-BLM-BOY', factoryId: F },
  demo_dep_konfeksiyon: { name: 'Konfeksiyon Bölümü', code: 'DEMO-BLM-KNF', factoryId: F },
  demo_dep_bakim: { name: 'Bakım ve Yardımcı Tesisler', code: 'DEMO-BLM-BKM', factoryId: F },
};

export const production_lines = {
  demo_line_iplik: { name: 'Ring İplik Hattı', code: 'DEMO-HAT-IPL', factoryId: F, departmentId: 'demo_dep_iplik' },
  demo_line_dokuma: { name: 'Dokuma Hattı', code: 'DEMO-HAT-DOK', factoryId: F, departmentId: 'demo_dep_dokuma' },
  demo_line_boya: { name: 'Boyahane ve Terbiye Hattı', code: 'DEMO-HAT-BOY', factoryId: F, departmentId: 'demo_dep_boya' },
  demo_line_konfeksiyon: { name: 'Konfeksiyon Hattı', code: 'DEMO-HAT-KNF', factoryId: F, departmentId: 'demo_dep_konfeksiyon' },
  demo_line_yardimci: { name: 'Yardımcı Tesisler', code: 'DEMO-HAT-YRD', factoryId: F, departmentId: 'demo_dep_bakim' },
};

export const machine_categories = {
  demo_cat_iplik: { name: 'İplik Makineleri', code: 'DEMO-KTG-IPL' },
  demo_cat_dokuma: { name: 'Dokuma Tezgâhları', code: 'DEMO-KTG-DOK' },
  demo_cat_boya: { name: 'Boyama Makineleri', code: 'DEMO-KTG-BOY' },
  demo_cat_terbiye: { name: 'Terbiye Makineleri', code: 'DEMO-KTG-TRB' },
  demo_cat_dikis: { name: 'Dikiş ve Kesim Makineleri', code: 'DEMO-KTG-DKS' },
  demo_cat_yardimci: { name: 'Yardımcı Ekipmanlar', code: 'DEMO-KTG-YRD' },
};

const m = (name, code, line, cat, year, status = 'operational', notes = 'Demo kaydı.') => ({
  name, code: `DEMO-${code}`, productionLineId: `demo_line_${line}`, categoryId: `demo_cat_${cat}`,
  status, serialNumber: `DEMO-SN-${code}`, commissionedAt: new Date(year, 2, 15), notes,
});
export const machines = {
  demo_mc_tarak: m('Tarak Makinesi 1', 'TRK-01', 'iplik', 'iplik', 2018),
  demo_mc_cer: m('Cer Makinesi 1', 'CER-01', 'iplik', 'iplik', 2018),
  demo_mc_ring1: m('Ring İplik Makinesi 1', 'RNG-01', 'iplik', 'iplik', 2019),
  demo_mc_ring2: m('Ring İplik Makinesi 2', 'RNG-02', 'iplik', 'iplik', 2019),
  demo_mc_dokuma1: m('Hava Jetli Dokuma Tezgâhı 1', 'DKM-01', 'dokuma', 'dokuma', 2020),
  demo_mc_dokuma2: m('Hava Jetli Dokuma Tezgâhı 2', 'DKM-02', 'dokuma', 'dokuma', 2020),
  demo_mc_dokuma3: m('Kancalı Dokuma Tezgâhı 3', 'DKM-03', 'dokuma', 'dokuma', 2012, 'inactive', 'Demo kaydı. Üretimden çekildi.'),
  demo_mc_jet: m('HT Jet Boyama Makinesi 1', 'JET-01', 'boya', 'boya', 2017, 'under_maintenance', 'Demo kaydı. Buhar kaçağı nedeniyle bakımda.'),
  demo_mc_jigger: m('Jigger Boyama Makinesi 1', 'JGR-01', 'boya', 'boya', 2016),
  demo_mc_ram: m('Ram (Germe-Kurutma) Makinesi 1', 'RAM-01', 'boya', 'terbiye', 2018),
  demo_mc_kesim: m('Otomatik Kumaş Kesim Makinesi 1', 'KSM-01', 'konfeksiyon', 'dikis', 2021),
  demo_mc_overlok: m('Overlok Dikiş Makinesi 4', 'OVL-04', 'konfeksiyon', 'dikis', 2021),
  demo_mc_kompresor: m('Vidalı Hava Kompresörü 1', 'KMP-01', 'yardimci', 'yardimci', 2019),
  demo_mc_kazan: m('Buhar Kazanı 1', 'KZN-01', 'yardimci', 'yardimci', 2015, 'out_of_service', 'Demo kaydı. Yıllık basınç testi bekliyor.'),
};

export const warehouses = {
  demo_wh_merkez: { name: 'Merkez Yedek Parça Deposu (Demo)', code: 'DEMO-DEPO-01', factoryId: F, location: 'Bakım atölyesi yanı, A Blok' },
  demo_wh_boyahane: { name: 'Boyahane Ara Deposu (Demo)', code: 'DEMO-DEPO-02', factoryId: F, location: 'Boyahane girişi, B Blok' },
};

const p = (name, code, unit, reorderLevel, wh = 'merkez') => ({ name, code: `DEMO-YP-${code}`, unit, reorderLevel, warehouseId: `demo_wh_${wh}`, description: 'Demo kaydı.' });
export const spare_parts = {
  demo_sp_rulman: p('Bilyalı Rulman 6204-2RS', '001', 'adet', 10),
  demo_sp_kayis: p('V Kayışı SPZ 1250', '002', 'adet', 5),
  demo_sp_filtre: p('Toz Emiş Filtresi', '003', 'adet', 4),
  demo_sp_balata: p('Çözgü Levendi Fren Balatası', '004', 'takım', 4),
  demo_sp_conta: p('Yüksek Isı Buhar Contası DN50', '005', 'adet', 6, 'boyahane'),
  demo_sp_yag: p('Endüstriyel Dişli Yağı ISO VG 68', '006', 'litre', 20),
  demo_sp_igne: p('Overlok Dikiş İğnesi 90/14', '007', 'kutu', 8),
  demo_sp_sensor: p('İndüktif Sensör M12', '008', 'adet', 3),
  demo_sp_hava: p('Kompresör Hava Filtresi', '009', 'adet', 2),
  demo_sp_invertor: p('Frekans İnvertörü 5,5 kW', '010', 'adet', 1),
};

// Stock entered by the manager, in order. `days` = days before the seed run.
export const stockEntries = {
  demo_mv_acilis_rulman: { part: 'demo_sp_rulman', type: 'in', quantity: 20, days: 45, note: 'Açılış stoğu' },
  demo_mv_acilis_kayis: { part: 'demo_sp_kayis', type: 'in', quantity: 12, days: 45, note: 'Açılış stoğu' },
  demo_mv_acilis_filtre: { part: 'demo_sp_filtre', type: 'in', quantity: 10, days: 45, note: 'Açılış stoğu' },
  demo_mv_acilis_balata: { part: 'demo_sp_balata', type: 'in', quantity: 6, days: 45, note: 'Açılış stoğu' },
  demo_mv_acilis_conta: { part: 'demo_sp_conta', type: 'in', quantity: 8, days: 45, note: 'Açılış stoğu' },
  demo_mv_acilis_yag: { part: 'demo_sp_yag', type: 'in', quantity: 60, days: 45, note: 'Açılış stoğu' },
  demo_mv_acilis_igne: { part: 'demo_sp_igne', type: 'in', quantity: 15, days: 45, note: 'Açılış stoğu' },
  demo_mv_acilis_sensor: { part: 'demo_sp_sensor', type: 'in', quantity: 5, days: 45, note: 'Açılış stoğu' },
  demo_mv_acilis_hava: { part: 'demo_sp_hava', type: 'in', quantity: 4, days: 45, note: 'Açılış stoğu' },
  demo_mv_acilis_invertor: { part: 'demo_sp_invertor', type: 'in', quantity: 1, days: 45, note: 'Açılış stoğu' },
  demo_mv_alim_rulman: { part: 'demo_sp_rulman', type: 'in', quantity: 20, days: 12, note: 'Tedarikçi teslimatı' },
  demo_mv_alim_igne: { part: 'demo_sp_igne', type: 'in', quantity: 10, days: 12, note: 'Tedarikçi teslimatı' },
  demo_mv_sayim_kayis: { part: 'demo_sp_kayis', type: 'adjustment', quantity: 1, decrease: true, days: 5, note: 'Sayım farkı: 1 adet hasarlı kayış ayrıldı' },
};

// Planned work the manager recorded; `history` = past completions. The next due
// date is the last completion plus the interval, as in the app.
export const maintenance_plans = {
  demo_plan_ring: {
    name: 'Ring makinesi iğ ve bilezik yağlaması', machineId: 'demo_mc_ring1', intervalDays: 30, status: 'active',
    description: 'Demo kaydı.', taskChecklist: ['İğ yataklarını yağla', 'Bilezikleri kontrol et', 'Kayış gerginliğini ölç'],
    history: {
      demo_rec_ring_1: { days: 50, durationMinutes: 90, summary: 'İğ yatakları yağlandı, iki bilezik temizlendi.' },
      demo_rec_ring_2: { days: 20, durationMinutes: 75, summary: 'Yağlama yapıldı, kayış gerginliği ayarlandı.' },
    },
  },
  demo_plan_ram: {
    name: 'Ram makinesi filtre ve fan temizliği', machineId: 'demo_mc_ram', intervalDays: 14, status: 'active',
    description: 'Demo kaydı. Geciken plan örneği.', taskChecklist: ['Elyaf filtrelerini temizle', 'Fan titreşimini ölç', 'Zincir yağını tamamla'],
    history: { demo_rec_ram_1: { days: 17, durationMinutes: 120, summary: 'Elyaf filtreleri temizlendi, fan titreşimi normal.' } },
  },
  demo_plan_kazan: {
    name: 'Buhar kazanı brülör bakımı', machineId: 'demo_mc_kazan', intervalDays: 90, status: 'paused',
    description: 'Demo kaydı. Kazan hizmet dışı olduğu için duraklatıldı.', taskChecklist: ['Brülör memesini temizle', 'Emniyet ventilini test et'],
    history: { demo_rec_kazan_1: { days: 50, durationMinutes: 180, summary: 'Brülör temizlendi, emniyet ventili test edildi.' } },
  },
};

export const fault_reports = {
  demo_flt_ring_titresim: { reporter: 'operator1', machineId: 'demo_mc_ring2', priority: 'high', status: 'in_progress', title: 'Ring makinesinde iğ titreşimi', description: 'Makinenin sağ tarafındaki iğlerde titreşim var, iplik kopuşu arttı.' },
  demo_flt_tarak_toz: { reporter: 'operator1', machineId: 'demo_mc_tarak', priority: 'normal', status: 'closed', title: 'Tarak makinesinde toz emişi zayıf', description: 'Emiş basıncı düştü, makine çevresinde elyaf birikiyor.', resolutionSummary: 'Tıkalı emiş filtresi değiştirildi, emiş basıncı normale döndü.' },
  demo_flt_cer_mukerrer: { reporter: 'operator1', machineId: 'demo_mc_cer', priority: 'low', status: 'cancelled', title: 'Cer makinesinde uyarı lambası yanıyor', description: 'Uyarı lambası kısa süre yandı, yeniden başlatınca söndü.' },
  demo_flt_dokuma_atki: { reporter: 'operator2', machineId: 'demo_mc_dokuma1', priority: 'critical', status: 'triaged', title: 'Atkı ipliği sürekli kopuyor', description: 'Tezgâh birkaç dakikada bir atkı kopuşu nedeniyle duruyor, üretim aksıyor.' },
  demo_flt_dokuma_fren: { reporter: 'operator2', machineId: 'demo_mc_dokuma2', priority: 'high', status: 'resolved', title: 'Çözgü levendi freni tutmuyor', description: 'Duruşta levent kayıyor, çözgü gerginliği bozuluyor.', resolutionSummary: 'Fren balataları değiştirildi, gerginlik ayarı yapıldı.' },
  demo_flt_kesim_sensor: { reporter: 'operator2', machineId: 'demo_mc_kesim', priority: 'normal', status: 'triaged', title: 'Kesim makinesi kumaşı algılamıyor', description: 'Kumaş serildiği halde sensör sinyal vermiyor, kesim başlamıyor.' },
  demo_flt_jet_buhar: { reporter: 'operator3', machineId: 'demo_mc_jet', priority: 'critical', status: 'in_progress', title: 'HT jet boyama makinesinde buhar kaçağı', description: 'Buhar giriş vanasının flanşından kaçak var. Makine güvenlik için durduruldu.' },
  demo_flt_ram_sicaklik: { reporter: 'operator3', machineId: 'demo_mc_ram', priority: 'high', status: 'open', title: 'Ram çıkış sıcaklığı dalgalanıyor', description: 'Üçüncü kabinde sıcaklık ayar değerinin 10-15 derece altına düşüyor.' },
  demo_flt_overlok_dikis: { reporter: 'operator3', machineId: 'demo_mc_overlok', priority: 'low', status: 'open', title: 'Overlok makinesi dikiş atlıyor', description: 'Kalın kumaşta dikiş atlaması görülüyor, iğne değişimi gerekebilir.' },
};

// `used` = parts consumed by the technician; completed work gets a record.
export const work_orders = {
  demo_wo_ring: { fault: 'demo_flt_ring_titresim', machineId: 'demo_mc_ring2', priority: 'high', status: 'in_progress', tech: 'technician1', dueDays: 1, title: 'İğ yataklarının kontrolü ve rulman değişimi', used: { demo_mv_kullanim_rulman: ['demo_sp_rulman', 2] } },
  demo_wo_tarak: { fault: 'demo_flt_tarak_toz', machineId: 'demo_mc_tarak', priority: 'normal', status: 'completed', tech: 'technician1', dueDays: 2, title: 'Toz emiş filtresi değişimi', used: { demo_mv_kullanim_filtre: ['demo_sp_filtre', 1] }, summary: 'Emiş filtresi değiştirildi, kanal temizlendi, emiş basıncı ölçüldü.', minutes: 45 },
  demo_wo_dokuma_atki: { fault: 'demo_flt_dokuma_atki', machineId: 'demo_mc_dokuma1', priority: 'critical', status: 'assigned', tech: 'technician2', dueDays: 1, title: 'Atkı atma sistemi ve hava jeti kontrolü' },
  demo_wo_dokuma_fren: { fault: 'demo_flt_dokuma_fren', machineId: 'demo_mc_dokuma2', priority: 'high', status: 'completed', tech: 'technician2', dueDays: 1, title: 'Çözgü levendi fren balatası değişimi', used: { demo_mv_kullanim_balata: ['demo_sp_balata', 2] }, summary: 'Balatalar değiştirildi, levent gerginliği ayarlandı ve deneme dokuması yapıldı.', minutes: 110 },
  demo_wo_jet: { fault: 'demo_flt_jet_buhar', machineId: 'demo_mc_jet', priority: 'critical', status: 'in_progress', tech: 'technician3', dueDays: 1, title: 'Buhar vanası flanş contası değişimi', used: { demo_mv_kullanim_conta: ['demo_sp_conta', 2, 'demo_wh_boyahane'] } },
  demo_wo_kompresor: { machineId: 'demo_mc_kompresor', priority: 'normal', status: 'completed', tech: 'technician3', dueDays: 3, title: 'Kompresör filtre ve yağ değişimi', description: 'Çalışma saatine bağlı koruyucu bakım.', used: { demo_mv_kullanim_hava: ['demo_sp_hava', 1], demo_mv_kullanim_yag: ['demo_sp_yag', 4] }, summary: 'Hava filtresi ve yağ değiştirildi, basınç değerleri normal.', minutes: 60 },
  demo_wo_kesim: { fault: 'demo_flt_kesim_sensor', machineId: 'demo_mc_kesim', priority: 'normal', status: 'open', dueDays: 4, title: 'Kumaş algılama sensörünün kontrolü' },
};

export const EXPECTED = {
  factories: 1, departments: 5, production_lines: 5, machine_categories: 6, machines: 14,
  warehouses: 2, spare_parts: 10, stock_movements: 19, maintenance_plans: 3,
  maintenance_records: 7, fault_reports: 9, work_orders: 7,
};
