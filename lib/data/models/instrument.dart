import '../../core/money.dart';

class Instrument {
  const Instrument(this.symbol, this.name, this.basePrice);
  final String symbol;
  final String name;

  /// Previous close / starting price in paise.
  final Paise basePrice;
}

/// The fixed universe of 10 tradable stocks.
const kInstruments = <Instrument>[
  Instrument('RELIANCE', 'Reliance Industries', 294550),
  Instrument('TCS', 'Tata Consultancy Services', 412025),
  Instrument('INFY', 'Infosys', 189010),
  Instrument('HDFCBANK', 'HDFC Bank', 168535),
  Instrument('ICICIBANK', 'ICICI Bank', 124560),
  Instrument('SBIN', 'State Bank of India', 81245),
  Instrument('ITC', 'ITC', 46830),
  Instrument('LT', 'Larsen & Toubro', 365075),
  Instrument('BHARTIARTL', 'Bharti Airtel', 158020),
  Instrument('AXISBANK', 'Axis Bank', 117590),
];

final Map<String, Instrument> kInstrumentBySymbol = {
  for (final i in kInstruments) i.symbol: i,
};
