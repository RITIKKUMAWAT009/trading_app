const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// e.g. "08 Dec 2026, 10:44:12"
String formatDateTime(DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(t.day)} ${_months[t.month - 1]} ${t.year}, '
      '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
}
