import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:urban_tanker_app/core/design_system/design_system.dart';
import 'package:urban_tanker_app/models/booking.dart';
import 'package:urban_tanker_app/models/display_label.dart';
import 'package:urban_tanker_app/screens/common/coordinate_picker_field.dart';
import 'package:urban_tanker_app/services/display_labels.dart';

void main() {
  test('service codes render as names without leaking service IDs', () {
    expect(displayServiceName('water_tanker'), 'Water tanker');
    expect(displayServiceName('emergency_water'), 'Emergency water');
    expect(
      displayServiceName({'service_code': 'water_tanker'}),
      'Water tanker',
    );
    expect(
      displayServiceName('008d8f6e-7e2c-4c28-9c9b-e6b47bf9f885'),
      'Service name unavailable',
    );
  });

  test('assignment details prefer names and never expose entity IDs', () {
    final order = {
      'vendor_id': 'vendor-123',
      'vendor_name': 'Northside Water',
      'vehicle_id': 'vehicle-456',
      'vehicle': {'registration_number': 'TN 01 AB 1234'},
      'driver_id': 'driver-789',
      'driver': {'full_name': 'Asha Kumar'},
    };

    expect(
      displayAssignedEntity(
        record: order,
        idKey: 'vendor_id',
        labelKeys: const ['vendor_name'],
        relatedKey: 'vendor',
        relatedLabelKeys: const ['name'],
      ),
      'Northside Water',
    );
    expect(
      displayAssignedEntity(
        record: order,
        idKey: 'vehicle_id',
        labelKeys: const ['registration_number'],
        relatedKey: 'vehicle',
        relatedLabelKeys: const ['registration_number'],
      ),
      'TN 01 AB 1234',
    );
    expect(
      displayAssignedEntity(
        record: order,
        idKey: 'driver_id',
        labelKeys: const ['driver_name'],
        relatedKey: 'driver',
        relatedLabelKeys: const ['full_name'],
      ),
      'Asha Kumar',
    );
    expect(
      displayEntityLabel(
        {'driver_id': 'driver-789', 'driver': 'driver-789'},
        idKeys: const ['driver_id'],
        labelKeys: const [],
        relatedKey: 'driver',
        relatedLabelKeys: const ['name'],
      ),
      isNull,
    );
    expect(
      displayAssignedEntity(
        record: {'driver_id': 'driver-789'},
        idKey: 'driver_id',
        labelKeys: const ['driver_name'],
        relatedKey: 'driver',
        relatedLabelKeys: const ['full_name', 'name'],
      ),
      'Assigned',
    );
  });

  test('location labels suppress raw coordinate pairs', () {
    expect(
      displayLocationLabel(
        candidates: const ['13.0827, 80.2707'],
        fallback: '',
      ),
      'Pinned map location',
    );
    expect(
      displayLocationLabel(
        candidates: const ['Anna Nagar, Chennai', '13.0827, 80.2707'],
      ),
      'Anna Nagar, Chennai',
    );
  });

  test('tracking snapshot uses display names instead of assigned IDs', () {
    final snapshot = TrackingSnapshot.fromJson({
      'orderId': 'order-1',
      'status': 'en_route',
      'trackingAvailable': true,
      'driver_id': 'driver-1',
      'driver': 'driver-1',
      'driver_name': 'Asha Kumar',
      'vehicle_id': 'vehicle-1',
      'vehicle': 'vehicle-1',
      'registration_number': 'TN 01 AB 1234',
    });

    expect(snapshot.driver, 'Asha Kumar');
    expect(snapshot.vehicle, 'TN 01 AB 1234');
  });

  testWidgets('coordinate fields show a location label instead of numbers', (
    tester,
  ) async {
    final latitude = TextEditingController(text: '13.0827');
    final longitude = TextEditingController(text: '80.2707');
    addTearDown(latitude.dispose);
    addTearDown(longitude.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          body: CoordinatePickerField(
            latitude: latitude,
            longitude: longitude,
          ),
        ),
      ),
    );

    expect(find.text('Map location selected'), findsOneWidget);
    expect(find.textContaining('13.0827'), findsNothing);
    expect(find.textContaining('80.2707'), findsNothing);
  });
}
