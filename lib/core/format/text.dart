/// Lowercases with the Turkish dotted and dotless i.
String trLower(String s) =>
    s.replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase();
