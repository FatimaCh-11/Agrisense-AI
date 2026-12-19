import 'market_locations.dart';

class MarketPrice {
  const MarketPrice(
      {required this.id,
      required this.crop,
      required this.mandi,
      required this.district,
      required this.price,
      required this.date,
      required this.source,
      required this.sample,
      this.sourceUrl,
      this.originalUnit,
      this.liveFeed = false,
      this.delayed});
  final String id, crop, mandi, district, source;
  final double price;
  final DateTime date;
  final bool sample;
  final String? sourceUrl, originalUnit;
  final bool? delayed;
  final bool liveFeed;

  factory MarketPrice.fromJson(Map<String, dynamic> json) => MarketPrice(
        id: json['id'] as String,
        crop: json['crop_type'] as String,
        mandi: canonicalMandiName(json['mandi_name'] as String),
        district: canonicalMandiDistrict(
            json['mandi_name'] as String, json['district'] as String),
        price: (json['price_per_maund_pkr'] as num).toDouble(),
        date: DateTime.parse(json['date'] as String),
        source: json['source'] as String,
        sample: json['is_sample_data'] as bool? ?? false,
        sourceUrl: json['source_url'] as String?,
        originalUnit: json['original_unit'] as String?,
        delayed: json['is_delayed'] as bool?,
        liveFeed: json['live_feed'] as bool? ?? false,
      );
}

class FarmLocation {
  const FarmLocation(
      {required this.name,
      required this.latitude,
      required this.longitude,
      required this.district});
  final String name, district;
  final double latitude, longitude;
  factory FarmLocation.fromJson(Map<String, dynamic> j) => FarmLocation(
      name: j['name'] as String,
      district: j['district'] as String,
      latitude: (j['latitude'] as num).toDouble(),
      longitude: (j['longitude'] as num).toDouble());
}

class CropMarketDefaults {
  const CropMarketDefaults(this.yieldMaundPerAcre, this.seed, this.fertilizer,
      this.pesticide, this.water, this.labour, this.diesel);
  final double yieldMaundPerAcre,
      seed,
      fertilizer,
      pesticide,
      water,
      labour,
      diesel;
}

const cropMarketDefaults = <String, CropMarketDefaults>{
  'wheat': CropMarketDefaults(33.92, 4500, 18000, 2500, 3500, 9000, 4500),
  'cotton': CropMarketDefaults(14.30, 6500, 22000, 10000, 5000, 16000, 7000),
  'maize': CropMarketDefaults(67.15, 7000, 17000, 2500, 4000, 10000, 5500),
  'rice': CropMarketDefaults(22.48, 8500, 19000, 3000, 8500, 13000, 6000),
  'potato': CropMarketDefaults(266, 38000, 28000, 9000, 6500, 24000, 9000),
  'sugarcane': CropMarketDefaults(745, 32000, 27000, 5000, 8000, 26000, 13000),
};

class ProfitEstimate {
  const ProfitEstimate(
      {required this.totalCost,
      required this.revenue,
      required this.profit,
      required this.breakEvenPrice,
      required this.yieldTotal});
  final double totalCost, revenue, profit, breakEvenPrice, yieldTotal;

  factory ProfitEstimate.calculate(
      {required double acres,
      required double yieldPerAcre,
      required double pricePerMaund,
      required double costsPerAcre}) {
    final totalCost = acres * costsPerAcre;
    final yieldTotal = acres * yieldPerAcre;
    final revenue = yieldTotal * pricePerMaund;
    return ProfitEstimate(
        totalCost: totalCost,
        revenue: revenue,
        profit: revenue - totalCost,
        breakEvenPrice: yieldTotal > 0 ? totalCost / yieldTotal : 0,
        yieldTotal: yieldTotal);
  }
}

