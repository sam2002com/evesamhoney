enum FieldType { text, number, email, phone, date, select, gps, image, toggle }

class HoneyField {
  final String key;
  final String label;
  final FieldType type;
  final bool required;

  /// For FieldType.select: the entity whose rows are offered.
  final String? lookup;

  /// For FieldType.gps: the paired longitude key (key holds the latitude).
  final String? key2;

  const HoneyField(this.key, this.label, this.type,
      {this.required = false, this.lookup, this.key2});
}

class HoneyEntity {
  final String name; // server-side entity key
  final String title;
  final String singular;
  final String icon; // material icon name, mapped in the home screen
  final List<HoneyField> fields;

  /// Keys shown on the list tile: first is the title, second the subtitle.
  final String titleKey;
  final String subtitleKey;

  const HoneyEntity(this.name, this.title, this.singular, this.icon,
      this.fields, this.titleKey, this.subtitleKey);
}

const farmer = HoneyEntity(
  'farmer',
  'Farmers',
  'Farmer',
  'person',
  [
    HoneyField('name', 'Name', FieldType.text, required: true),
    HoneyField('email', 'Email', FieldType.email),
    HoneyField('mobile', 'Mobile', FieldType.phone, required: true),
  ],
  'name',
  'mobile',
);

const farm = HoneyEntity(
  'farm',
  'Farms',
  'Farm',
  'landscape',
  [
    HoneyField('farmerid', 'Farmer', FieldType.select,
        required: true, lookup: 'farmer'),
    HoneyField('county', 'County', FieldType.text, required: true),
    HoneyField('subcounty', 'Subcounty', FieldType.text),
    HoneyField('ward', 'Ward', FieldType.text),
    HoneyField('area', 'Area (acres)', FieldType.number),
    HoneyField('gps_lat', 'GPS', FieldType.gps, key2: 'gps_lng'),
  ],
  'label',
  'county',
);

const apiary = HoneyEntity(
  'apiary',
  'Apiaries',
  'Apiary',
  'hive',
  [
    HoneyField('farmid', 'Farm', FieldType.select,
        required: true, lookup: 'farm'),
    HoneyField('name', 'Name', FieldType.text, required: true),
    HoneyField('no', 'Apiary No', FieldType.text, required: true),
    HoneyField('gps_lat', 'GPS', FieldType.gps, key2: 'gps_lng'),
    HoneyField('geofence_m', 'Geofence radius (m)', FieldType.number),
    HoneyField('image', 'Photo', FieldType.image),
  ],
  'name',
  'no',
);

const beehive = HoneyEntity(
  'beehive',
  'Beehives',
  'Beehive',
  'home_work',
  [
    HoneyField('apiaryid', 'Apiary', FieldType.select,
        required: true, lookup: 'apiary'),
    HoneyField('no', 'Hive No', FieldType.text, required: true),
    HoneyField('date_installed', 'Date installed', FieldType.date,
        required: true),
    HoneyField('date_bees_settled', 'Date bees settled', FieldType.date),
  ],
  'no',
  'stage_name',
);

const harvest = HoneyEntity(
  'honey_harvest',
  'Harvests',
  'Harvest',
  'opacity',
  [
    HoneyField('beehiveid', 'Beehive', FieldType.select,
        required: true, lookup: 'beehive'),
    HoneyField('harvestdate', 'Harvest date', FieldType.date, required: true),
    HoneyField('honey_kg', 'Honey (kg)', FieldType.number, required: true),
    HoneyField('wax_kg', 'Wax (kg)', FieldType.number),
    HoneyField('comb_intact', 'Comb left intact', FieldType.toggle),
  ],
  'label',
  'harvestdate',
);

const honeyEntities = [farmer, farm, apiary, beehive, harvest];
