import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/paginated_result.dart';

class CustomerAddressItem {
  const CustomerAddressItem({
    this.id,
    required this.address,
    this.city,
    this.country,
    this.label = 'Main',
  });

  final String? id;
  final String address;
  final String? city;
  final String? country;
  final String label;

  String get formatted {
    return [
      address,
      city,
      country,
    ].where((e) => e != null && e.trim().isNotEmpty).join(', ');
  }

  factory CustomerAddressItem.fromJson(Map<String, dynamic> json) {
    return CustomerAddressItem(
      id: json['id']?.toString(),
      address: (json['address'] ?? '').toString(),
      city: json['city']?.toString(),
      country: json['country']?.toString(),
      label: (json['label'] ?? 'Main').toString(),
    );
  }

  Map<String, dynamic> toWriteJson() => {
    if (id != null && id!.isNotEmpty) 'id': id,
    'address': address.trim(),
    if (city != null && city!.trim().isNotEmpty) 'city': city!.trim(),
    if (country != null && country!.trim().isNotEmpty)
      'country': country!.trim(),
    'label': label.trim().isEmpty ? 'Main' : label.trim(),
  };
}

class CustomerItem {
  const CustomerItem({
    required this.id,
    required this.name,
    required this.contactPerson,
    required this.email,
    required this.phone,
    required this.status,
    this.notes,
    this.version = 0,
    this.addresses = const [],
  });

  final String id;
  final String name;
  final String contactPerson;
  final String email;
  final String phone;
  final String status; // ACTIVE | INACTIVE
  final String? notes;
  final int version;
  final List<CustomerAddressItem> addresses;

  factory CustomerItem.fromJson(Map<String, dynamic> json) {
    final rawAddrs = json['addresses'];
    return CustomerItem(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      contactPerson: (json['contactPerson'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      status: (json['status'] ?? 'ACTIVE').toString(),
      notes: json['notes']?.toString(),
      version:
          json['version'] is int
              ? json['version'] as int
              : int.tryParse('${json['version'] ?? 0}') ?? 0,
      addresses:
          rawAddrs is List
              ? rawAddrs
                  .whereType<Map>()
                  .map(
                    (e) => CustomerAddressItem.fromJson(
                      Map<String, dynamic>.from(e),
                    ),
                  )
                  .toList()
              : const [],
    );
  }
}

abstract class CustomerRepository {
  Future<PaginatedResult<CustomerItem>> listCustomers({
    int page = 0,
    int size = 20,
    String? q,
    String? status,
    String? sort,
  });

  Future<CustomerItem> getCustomer(String id);

  Future<CustomerItem> saveCustomer({
    String? id,
    int? expectedVersion,
    required String name,
    required String contactPerson,
    required String email,
    required String phone,
    required String status,
    required List<CustomerAddressItem> addresses,
    String? notes,
  });

  Future<void> deleteCustomer(String id);
}

class RemoteCustomerRepository implements CustomerRepository {
  RemoteCustomerRepository(this._client);

  final ScwmsApiClient _client;

  @override
  Future<PaginatedResult<CustomerItem>> listCustomers({
    int page = 0,
    int size = 20,
    String? q,
    String? status,
    String? sort,
  }) async {
    final data = await _client.get(
      '/api/v1/customers',
      queryParameters: {
        'page': page,
        'size': size,
        if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
        if (status != null && status.isNotEmpty) 'status': status,
        if (sort != null && sort.isNotEmpty) 'sort': sort,
      },
    );
    return PaginatedResult.fromJson(data, CustomerItem.fromJson);
  }

  @override
  Future<CustomerItem> getCustomer(String id) async {
    final data = await _client.get('/api/v1/customers/$id');
    return CustomerItem.fromJson(data);
  }

  @override
  Future<CustomerItem> saveCustomer({
    String? id,
    int? expectedVersion,
    required String name,
    required String contactPerson,
    required String email,
    required String phone,
    required String status,
    required List<CustomerAddressItem> addresses,
    String? notes,
  }) async {
    final payload = <String, dynamic>{
      'name': name.trim(),
      'contactPerson': contactPerson.trim(),
      'email': email.trim(),
      'phone': phone.trim(),
      'status': status,
      'addresses': addresses.map((a) => a.toWriteJson()).toList(),
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      if (id != null && expectedVersion != null)
        'expectedVersion': expectedVersion,
    };
    final data =
        id == null
            ? await _client.post('/api/v1/customers', data: payload)
            : await _client.patch('/api/v1/customers/$id', data: payload);
    return CustomerItem.fromJson(data);
  }

  @override
  Future<void> deleteCustomer(String id) =>
      _client.delete('/api/v1/customers/$id');
}

class FixtureCustomerRepository implements CustomerRepository {
  final List<CustomerItem> _customers = [
    const CustomerItem(
      id: '1',
      name: 'Horizon Tech',
      contactPerson: 'Layla Hassan',
      email: 'procurement@horizontech.example',
      phone: '+971 4 555 0210',
      status: 'ACTIVE',
      version: 1,
      addresses: [
        CustomerAddressItem(
          id: '101',
          label: 'HQ',
          address: 'DIFC Gate Avenue, Bldg 4',
          city: 'Dubai',
          country: 'UAE',
        ),
      ],
    ),
    const CustomerItem(
      id: '2',
      name: 'Al-Noor Trading',
      contactPerson: 'Faisal Omar',
      email: 'orders@alnoortrading.example',
      phone: '+971 2 555 0184',
      status: 'ACTIVE',
      version: 1,
      addresses: [
        CustomerAddressItem(
          id: '102',
          label: 'Main',
          address: 'Corniche Road, Tower 2',
          city: 'Abu Dhabi',
          country: 'UAE',
        ),
      ],
    ),
  ];

  @override
  Future<PaginatedResult<CustomerItem>> listCustomers({
    int page = 0,
    int size = 20,
    String? q,
    String? status,
    String? sort,
  }) async {
    var list = List<CustomerItem>.from(_customers);
    if (q != null && q.trim().isNotEmpty) {
      final needle = q.trim().toLowerCase();
      list =
          list
              .where(
                (c) =>
                    c.name.toLowerCase().contains(needle) ||
                    c.contactPerson.toLowerCase().contains(needle) ||
                    c.email.toLowerCase().contains(needle),
              )
              .toList();
    }
    if (sort == 'name,asc') {
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    } else if (sort == 'name,desc') {
      list.sort((a, b) => b.name.toLowerCase().compareTo(a.name.toLowerCase()));
    } else if (sort == 'status,asc') {
      list.sort((a, b) => a.status.compareTo(b.status));
    }
    if (status != null && status.isNotEmpty) {
      list = list.where((c) => c.status == status).toList();
    }
    return PaginatedResult(
      items: list,
      page: page,
      size: size,
      totalElements: list.length,
      totalPages: 1,
    );
  }

  @override
  Future<CustomerItem> getCustomer(String id) async {
    return _customers.firstWhere(
      (c) => c.id == id,
      orElse: () => _customers.first,
    );
  }

  @override
  Future<CustomerItem> saveCustomer({
    String? id,
    int? expectedVersion,
    required String name,
    required String contactPerson,
    required String email,
    required String phone,
    required String status,
    required List<CustomerAddressItem> addresses,
    String? notes,
  }) async {
    final item = CustomerItem(
      id: id ?? '${_customers.length + 10}',
      name: name.trim(),
      contactPerson: contactPerson.trim(),
      email: email.trim(),
      phone: phone.trim(),
      status: status,
      notes: notes?.trim(),
      version: (expectedVersion ?? 0) + 1,
      addresses: addresses,
    );
    final idx = _customers.indexWhere((c) => c.id == item.id);
    if (idx >= 0) {
      _customers[idx] = item;
    } else {
      _customers.insert(0, item);
    }
    return item;
  }

  @override
  Future<void> deleteCustomer(String id) async {
    _customers.removeWhere((c) => c.id == id);
  }
}

final customerRepositoryProvider = Provider<CustomerRepository>((ref) {
  return RemoteCustomerRepository(ref.watch(apiClientProvider));
});
