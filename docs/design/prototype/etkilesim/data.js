/* Melfi etkileşim prototipi: örnek veri.
   Kasım 2026 (bugün 28 Kasım) ve karşılaştırma için Ekim 2026. Bütün toplamlar satırlardan hesaplanır;
   aynı olgu (Bonus'un son ödemesi, kart borcu) tek değişkendir ve ekranın her yeri onu okur.
   Yayından önce gerçek veriyle değiştirilecek örnek değerler bu dosyadadır. */
(() => {
  const TODAY = { y: 2026, m: 10, d: 28 }; // m sıfırdan: 10 = Kasım

  const categories = [
    { id: 'market', name: 'Market', type: 'gider', icon: 0xe15c, budget: 5000 },
    { id: 'yemek', name: 'Dışarıda yemek', type: 'gider', icon: 0xe2f6, budget: 1500 },
    { id: 'ulasim', name: 'Ulaşım', type: 'gider', icon: 0xe1d5, budget: 2500 },
    { id: 'fatura', name: 'Faturalar', type: 'gider', icon: 0xe3d3, budget: 2000 },
    { id: 'kira', name: 'Kira', type: 'gider', icon: 0xe0f5 },
    { id: 'kredi', name: 'Kredi', type: 'gider', icon: 0xe23a },
    { id: 'taksit', name: 'Taksit', type: 'gider', icon: 0xe0aa },
    { id: 'saglik', name: 'Sağlık', type: 'gider', icon: 0xe36e },
    { id: 'abonelik', name: 'Abonelik', type: 'gider', icon: 0xe146 },
    { id: 'diger', name: 'Diğer', type: 'gider', icon: 0xe0b6 },
    { id: 'maas', name: 'Maaş', type: 'gelir', icon: 0xe062 },
    { id: 'serbest', name: 'Serbest iş', type: 'gelir', icon: 0xe1cd },
    { id: 'diger-gelir', name: 'Diğer', type: 'gelir', icon: 0xe0b6 },
  ];

  const accounts = [{ id: 'vadesiz', name: 'Vadesiz hesap', short: 'Vadesiz' }];

  // Kart rengi kullanıcının seçimidir (kimlik, veri değil). Borç: kart harcamaları − kart ödemeleri.
  const cards = [
    { id: 'bonus', name: 'Garanti Bonus', short: 'Bonus', last4: '4821', colour: '#1F5C45', limit: 40000, debt: 12480,
      statement: { y: 2026, m: 10, d: 20 }, due: { y: 2026, m: 10, d: 30 }, isDefault: true },
    { id: 'world', name: 'Yapı Kredi World', short: 'World', last4: '0937', colour: '#5B3A63', limit: 25000, debt: 3150,
      statement: { y: 2026, m: 11, d: 2 }, due: { y: 2026, m: 11, d: 12 }, isDefault: false },
  ];

  const loans = [
    { id: 'ihtiyac', name: 'İhtiyaç kredisi', principal: 60000, instalment: 3800, left: 9, next: { y: 2026, m: 11, d: 5 } },
  ];

  const recurring = [
    { id: 'r-maas', name: 'Maaş', cat: 'maas', type: 'gelir', amount: 42000, day: 1, freq: 'Aylık', src: 'vadesiz' },
    { id: 'r-kira', name: 'Kira', cat: 'kira', type: 'gider', amount: 15000, day: 1, freq: 'Aylık', src: 'vadesiz' },
    { id: 'r-kredi', name: 'Kredi taksiti', cat: 'kredi', type: 'gider', amount: 3800, day: 5, freq: 'Aylık', src: 'vadesiz', loan: 'ihtiyac' },
    { id: 'r-internet', name: 'İnternet', cat: 'fatura', type: 'gider', amount: 449, day: 6, freq: 'Aylık', src: 'world' },
    { id: 'r-spotify', name: 'Spotify', cat: 'abonelik', type: 'gider', amount: 99, day: 8, freq: 'Aylık', src: 'world' },
  ];

  const installments = [
    { id: 'tv', name: 'Televizyon', cat: 'taksit', total: 6000, count: 6, paid: 2, day: 18, src: 'bonus' },
  ];

  let seq = 0;
  const mv = (m, d, name, cat, type, amount, src, extra = {}) => ({ id: 'h' + (++seq), y: 2026, m, d, name, cat, type, amount, src, note: '', ...extra });

  const movements = [
    // Ekim 2026: karşılaştırma ayı
    mv(9, 1, 'Maaş', 'maas', 'gelir', 42000, 'vadesiz', { rec: 'r-maas' }),
    mv(9, 1, 'Kira', 'kira', 'gider', 15000, 'vadesiz', { rec: 'r-kira' }),
    mv(9, 4, 'Market', 'market', 'gider', 1630, 'vadesiz'),
    mv(9, 5, 'Kredi taksiti', 'kredi', 'gider', 3800, 'vadesiz', { rec: 'r-kredi' }),
    mv(9, 5, 'Elektrik', 'fatura', 'gider', 910, 'vadesiz'),
    mv(9, 6, 'İnternet', 'fatura', 'gider', 449, 'world', { rec: 'r-internet' }),
    mv(9, 8, 'Spotify', 'abonelik', 'gider', 99, 'world', { rec: 'r-spotify' }),
    mv(9, 11, 'Market', 'market', 'gider', 2410, 'vadesiz'),
    mv(9, 13, 'Benzin', 'ulasim', 'gider', 1680, 'world'),
    mv(9, 17, 'Restoran', 'yemek', 'gider', 1842, 'world'),
    mv(9, 18, 'Televizyon', 'taksit', 'gider', 1000, 'bonus', { inst: { id: 'tv', n: 1 } }),
    mv(9, 22, 'Market', 'market', 'gider', 1320, 'vadesiz'),
    mv(9, 30, 'Market', 'market', 'gider', 1570, 'vadesiz'),
    // Kasım 2026: 15 hareket, 2 gelir ve 13 gider
    mv(10, 1, 'Maaş', 'maas', 'gelir', 42000, 'vadesiz', { rec: 'r-maas' }),
    mv(10, 1, 'Kira', 'kira', 'gider', 15000, 'vadesiz', { rec: 'r-kira' }),
    mv(10, 3, 'Market', 'market', 'gider', 1240, 'vadesiz', { note: 'Migros' }),
    mv(10, 5, 'Elektrik', 'fatura', 'gider', 860, 'vadesiz'),
    mv(10, 5, 'Kredi taksiti', 'kredi', 'gider', 3800, 'vadesiz', { rec: 'r-kredi' }),
    mv(10, 6, 'İnternet', 'fatura', 'gider', 449, 'world', { rec: 'r-internet' }),
    mv(10, 8, 'Spotify', 'abonelik', 'gider', 99, 'world', { rec: 'r-spotify' }),
    mv(10, 12, 'Market', 'market', 'gider', 2180, 'vadesiz'),
    mv(10, 14, 'Serbest iş', 'serbest', 'gelir', 6500, 'vadesiz', { note: 'Logo çalışması' }),
    mv(10, 15, 'Benzin', 'ulasim', 'gider', 1750, 'world'),
    mv(10, 18, 'Televizyon', 'taksit', 'gider', 1000, 'bonus', { inst: { id: 'tv', n: 2 } }),
    mv(10, 21, 'Restoran', 'yemek', 'gider', 1420, 'world'),
    mv(10, 24, 'Market', 'market', 'gider', 960, 'vadesiz', { note: 'Migros' }),
    mv(10, 28, 'Kahve', 'yemek', 'gider', 185, 'bonus'),
    mv(10, 28, 'Eczane', 'saglik', 'gider', 340, 'bonus'),
  ];

  const lastBackup = { y: 2026, m: 10, d: 24, time: '21:02' };

  /* ---------- hesaplar ---------- */
  const inMonth = (rows, y, m) => rows.filter((r) => r.y === y && r.m === m);
  const upTo = (rows, d) => rows.filter((r) => r.d <= d);
  const sum = (rows, type) => rows.filter((r) => r.type === type).reduce((a, r) => a + r.amount, 0);
  const totals = (rows) => { const gelen = sum(rows, 'gelir'), giden = sum(rows, 'gider'); return { gelen, giden, net: gelen - giden }; };
  const byCategory = (rows) => {
    const map = new Map();
    rows.filter((r) => r.type === 'gider').forEach((r) => map.set(r.cat, (map.get(r.cat) || 0) + r.amount));
    return [...map.entries()].map(([cat, value]) => ({ cat, value })).sort((a, b) => b.value - a.value);
  };
  // gün gün birikimli seri: days gün boyunca, tip 'gelir' | 'gider' | 'net'
  const cumulative = (rows, days, kind) => {
    const out = []; let acc = 0;
    for (let d = 1; d <= days; d++) {
      rows.filter((r) => r.d === d).forEach((r) => {
        if (kind === 'net') acc += r.type === 'gelir' ? r.amount : r.type === 'gider' ? -r.amount : 0;
        else if (r.type === kind) acc += r.amount;
      });
      out.push(acc);
    }
    return out;
  };
  const daysIn = (y, m) => new Date(y, m + 1, 0).getDate();
  const dayDiff = (a, b) => Math.round((Date.UTC(b.y, b.m, b.d) - Date.UTC(a.y, a.m, a.d)) / 86400000);

  window.MelfiData = { TODAY, categories, accounts, cards, loans, recurring, installments, movements, lastBackup,
    inMonth, upTo, sum, totals, byCategory, cumulative, daysIn, dayDiff };

  /* ---------- tutarlılık kontrolleri: tarayıcı konsolunda okunur ---------- */
  const kas = inMonth(movements, 2026, 10), eki = inMonth(movements, 2026, 9);
  const t = totals(kas), te = totals(upTo(eki, 28));
  console.assert(kas.length === 15, 'Kasım: 15 hareket', kas.length);
  console.assert(kas.filter((r) => r.type === 'gelir').length === 2 && kas.filter((r) => r.type === 'gider').length === 13, 'Kasım: 2 gelir, 13 gider');
  console.assert(t.gelen === 48500, 'Gelen 48.500', t.gelen);
  console.assert(t.giden === 29283, 'Giden 29.283', t.giden);
  console.assert(t.net === 19217 && t.net === t.gelen - t.giden, 'Net 19.217', t.net);
  console.assert(byCategory(kas).reduce((a, c) => a + c.value, 0) === t.giden && byCategory(kas).length === 9, 'Kategoriler Giden toplamını verir');
  console.assert(te.gelen === 42000 && te.giden === 30140 && te.net === 11860, 'Ekim aynı gün: 42.000 / 30.140 / 11.860', te);
  console.assert(t.gelen - te.gelen === 6500 && t.giden - te.giden === -857 && t.net - te.net === 7357, 'Farklar +6.500 / −857 / +7.357');
  console.assert(cumulative(kas, 28, 'gider').at(-1) === t.giden, 'Birikimli seri Giden ile biter');
  const budgeted = categories.filter((c) => c.budget);
  const spentB = budgeted.reduce((a, c) => a + sum(kas.filter((r) => r.cat === c.id), 'gider'), 0);
  console.assert(spentB === 9044 && budgeted.reduce((a, c) => a + c.budget, 0) === 11000, 'Bütçe 9.044 / 11.000', spentB);
  console.assert(cards.reduce((a, c) => a + c.debt, 0) === 15630 && cards.reduce((a, c) => a + c.limit - c.debt, 0) === 49370, 'Kart borcu 15.630, kalan limit 49.370');
  const bonusAfter = kas.filter((r) => r.src === 'bonus' && r.d > cards[0].statement.d && r.type === 'gider').reduce((a, r) => a + r.amount, 0);
  console.assert(bonusAfter === 525, 'Bonus ekstreden sonra 525', bonusAfter);
  console.assert(dayDiff(TODAY, cards[0].due) === 2, 'Bonus son ödemeye 2 gün');
  console.assert(loans[0].left * loans[0].instalment === 34200, 'Kredi kalan 34.200');
  console.assert((installments[0].count - installments[0].paid) * (installments[0].total / installments[0].count) === 4000, 'Televizyon kalan 4.000');
  console.assert(recurring.filter((r) => r.type === 'gider').reduce((a, r) => a + r.amount, 0) === 19348, 'Tekrarlayan giden 19.348');
  const dayTotals = {}; kas.forEach((r) => { dayTotals[r.d] = (dayTotals[r.d] || 0) + (r.type === 'gelir' ? r.amount : -r.amount); });
  console.assert(Object.values(dayTotals).reduce((a, v) => a + v, 0) === t.net && dayTotals[28] === -525 && dayTotals[1] === 27000 && dayTotals[5] === -4660, 'Gün toplamları', dayTotals);
})();
