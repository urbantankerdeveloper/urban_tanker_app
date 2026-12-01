import 'package:flutter_test/flutter_test.dart';

import 'package:urban_tanker_app/services/record_details.dart';

void main() {
  test('hides identifiers in record details by default', () {
    final details = formatRecordDetails({
      'id': 'vendor-123',
      'full_name': 'Asha Kumar',
      'vendorId': 'linked-vendor-456',
      'metadata': {
        'owner_profile_id': 'profile-789',
        'region': 'North',
      },
    });

    expect(details, contains('Name: Asha Kumar'));
    expect(details, contains('Region: North'));
    expect(details, isNot(contains('vendor-123')));
    expect(details, isNot(contains('linked-vendor-456')));
    expect(details, isNot(contains('profile-789')));
  });

  test('booking details can opt in to identifiers', () {
    final details = formatRecordDetails(
      {'id': 'booking-123', 'vendor_id': 'vendor-456'},
      includeIdentifiers: true,
    );

    expect(details, contains('Record ID: booking-123'));
    expect(details, contains('Vendor ID: vendor-456'));
  });

  test('record details replace numeric coordinates with a location label', () {
    final details = formatRecordDetails({
      'latitude': 13.0827,
      'longitude': 80.2707,
    });

    expect(details, contains('Location: Pinned map location'));
    expect(details, isNot(contains('13.0827')));
    expect(details, isNot(contains('80.2707')));
  });

  test('record details prefer an existing location label over coordinates', () {
    final details = formatRecordDetails({
      'address_text': 'Anna Nagar, Chennai',
      'latitude': 13.0827,
      'longitude': 80.2707,
    });

    expect(details, contains('Location: Anna Nagar, Chennai'));
    expect(details, isNot(contains('13.0827')));
    expect(details, isNot(contains('80.2707')));
  });

  test('record details suppress coordinate-pair location strings', () {
    final details = formatRecordDetails({
      'location': '13.0827, 80.2707',
    });

    expect(details, 'Location: Pinned map location');
    expect(details, isNot(contains('13.0827')));
    expect(details, isNot(contains('80.2707')));
  });
}
