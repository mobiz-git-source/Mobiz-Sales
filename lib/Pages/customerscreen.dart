import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:mobizapp/confg/brand.dart';
import 'package:fluttertoast/fluttertoast.dart';

import 'package:mobizapp/Models/appstate.dart';
import 'package:mobizapp/Models/customerdetails.dart';
import 'package:mobizapp/Pages/customerdetailscreen.dart';
import 'package:mobizapp/Pages/customerregistration.dart';
import 'package:mobizapp/Utilities/rest_ds.dart';
import 'package:mobizapp/confg/appconfig.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shimmer/shimmer.dart';
import 'package:http/http.dart' as http;
import 'package:mobizapp/Utilities/location_utils.dart';
import 'package:mobizapp/Utilities/session_guard.dart';
import '../Components/commonwidgets.dart';
import '../Models/Store_model.dart';
import '../confg/sizeconfig.dart';


class CustomersDataScreen extends StatefulWidget {
  static const routeName = "/CustomersScreen";
  static List<Data> loadedCustomerList = [];
  const CustomersDataScreen({super.key});

  @override
  State<CustomersDataScreen> createState() => _CustomersDataScreenState();
}

class _CustomersDataScreenState extends State<CustomersDataScreen> {
// AFTER
CustomerData customer = CustomerData();
bool _initDone = false;
  bool _nodata = false;
  // (2026-12-09) a failed load is not "No Data": keep what was shown, say what
  // went wrong and offer Retry (was: any error or a missing route showed No Data)
  String? _loadError;
  Future<void>? _loading;
  List<Data> filteredCustomers = [];
  String searchQuery = '';
  bool _isSearching = false;
  bool showFields = false;

  // AFTER
  @override
  void initState() {
    super.initState();
    // show the list from the last visit at once, then refresh it
    if (CustomersDataScreen.loadedCustomerList.isNotEmpty) {
      customer = CustomerData(data: List.of(CustomersDataScreen.loadedCustomerList));
      filteredCustomers = customer.data!;
      _initDone = true;
    }
    getCustomerDetails();
    requestLocationPermission();
    fetchStoreDetail().then((storeDetail) {
      if (!mounted) return;
      if (storeDetail != null && storeDetail.comapny_id == 5) {
        setState(() {
          showFields = true;
        });
      } else {
        setState(() {
          showFields = false;
        });
      }
    });
  }

  Future<void> requestLocationPermission() async {
    // (2026-12-09) the customer list doesn't depend on the location: asking for
    // it no longer loads the list a second time (two loads raced, and a failed
    // second one replaced a good list with "No Data")
    var status = await Permission.location.status;
    if (status.isDenied) {
      if (await Permission.location.request().isGranted) {
        // nothing to reload
      } else {
        Fluttertoast.showToast(
          msg: "Location permission is required to use this feature.",
          toastLength: Toast.LENGTH_LONG,
          gravity: ToastGravity.CENTER,
          backgroundColor: Colors.red,
          textColor: Colors.white,
          fontSize: 16.0,
        );
      }
    } else if (status.isPermanentlyDenied) {
      openAppSettings();
    }
  }

  void _searchCustomer(String query) {
    final filteredList = (customer.data ?? const <Data>[]).where((customer) {
      final customerName = customer.name?.toLowerCase() ?? '';
      final searchLower = query.toLowerCase();
      return customerName.contains(searchLower);
    }).toList();

    setState(() {
      searchQuery = query;
      filteredCustomers = filteredList;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppConfig.colorPrimary,
        iconTheme: const IconThemeData(color: AppConfig.backButtonColor),
        title: _isSearching
            ? TextField(
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Search...',
                  hintStyle: TextStyle(color: Colors.white),
                  border: InputBorder.none,
                ),
                onChanged: (query) {
                  _searchCustomer(query);
                },
                style: const TextStyle(color: Colors.white),
              )
            : const Text(
                'Shops',
                style: AppConfig.pageTitleStyle,
              ),
        actions: [
          _isSearching
              ? IconButton(
                  icon: const Icon(Icons.cancel),
                  onPressed: () {
                    setState(() {
                      _isSearching = false;
                      searchQuery = '';
                      filteredCustomers = customer.data ?? [];
                    });
                  },
                )
              : IconButton(
                  icon: const Icon(Icons.search, size: 30),
                  onPressed: () {
                    setState(() {
                      _isSearching = true;
                    });
                  },
                ),
          IconButton(
            icon: Icon(
              Icons.add,
              size: 30,
              color: AppConfig.backgroundColor,
            ),
            onPressed: () async {
              final result = await Navigator.pushNamed(
                context,
                CustomerRegistration.routeName,
                arguments: {
                  'customerList':
                      customer.data ?? CustomersDataScreen.loadedCustomerList,
                },
              );
     // AFTER
           if (result == true) {
  getCustomerDetails();
}
            },
          ),
          CommonWidgets.horizontalSpace(3),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => getCustomerDetails(),
        child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          children: [
            if (_loadError != null)
              _errorBanner(),
            (_initDone && !_nodata)
                ? ListView.separated(
                    padding: EdgeInsets.zero,
                    physics: const NeverScrollableScrollPhysics(),
                    shrinkWrap: true,
                    separatorBuilder: (BuildContext context, int index) =>
                        const SizedBox(height: 2),
                    itemCount: (searchQuery.isEmpty
                            ? customer.data!
                            : filteredCustomers)
                        .length,
                    itemBuilder: (context, index) => _customersCard(
                        searchQuery.isEmpty
                            ? customer.data![index]
                            : filteredCustomers[index]),
                  )
                : (_nodata && _initDone)
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                            CommonWidgets.verticalSpace(3),
                            const Center(
                              child: Text('No shops on your route'),
                            ),
                          ])
                : (_loadError != null && _initDone)
                    ? const SizedBox.shrink()
                    : Shimmer.fromColors(
                        baseColor:
                            AppConfig.buttonDeactiveColor.withOpacity(0.1),
                        highlightColor: AppConfig.backButtonColor,
                        child: Center(
                          child: Column(
                            children: [
                              CommonWidgets.loadingContainers(
                                  height: SizeConfig.blockSizeVertical * 10,
                                  width: SizeConfig.blockSizeHorizontal * 90),
                              CommonWidgets.loadingContainers(
                                  height: SizeConfig.blockSizeVertical * 10,
                                  width: SizeConfig.blockSizeHorizontal * 90),
                              CommonWidgets.loadingContainers(
                                  height: SizeConfig.blockSizeVertical * 10,
                                  width: SizeConfig.blockSizeHorizontal * 90),
                            ],
                          ),
                        ),
                      ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _errorBanner() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: Material(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
          child: Row(
            children: [
              Icon(Icons.cloud_off_rounded, color: Colors.red.shade400),
              const SizedBox(width: 10),
              Expanded(
                child: Text(_loadError!,
                    style: TextStyle(color: Colors.red.shade700, fontSize: 13)),
              ),
              TextButton(
                onPressed: () => getCustomerDetails(),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _customersCard(Data data) {
    Future<void> _openMapScreen() async {
      final p = LocationUtils.parse(data.location);
      if (p == null) {
        Fluttertoast.showToast(
          msg: "Location not available for this customer",
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.CENTER,
          backgroundColor: Colors.red,
          textColor: Colors.white,
          fontSize: 16.0,
        );
        return;
      }
      final ok = await LocationUtils.startNavigation(p.lat, p.lng);
      if (!ok && mounted) {
        Fluttertoast.showToast(msg: "Could not open Google Maps");
      }
    }

    return InkWell(
      onTap: () async {
        final result = await Navigator.of(context)
            .pushNamed(CustomerDetailsScreen.routeName, arguments: {
          'name': data.name!,
          'address': data.address,
          'phone': data.contactNumber,
          'mail': data.email,
          'location': data.location,
          'cust_image': data.img,
          'customerType': '',
          'days': data.creditDays,
          'creditLimit': data.creditLimit,
          'paymentTerms': data.paymentTerms,
          'provinceId': data.provinceId,
          'routeId': data.routeId,
          'price_group_id': data.pricegroupId,
          'trn': data.trn,
          'whatsappNumber': data.whatsappNumber,
          'code': data.code,
          'balance': '',
          'total': '',
          'id': data.id,
        });
   // AFTER
     if (result == true) {
  getCustomerDetails();
}
      },
      // (2026-12-12) white tile, round photo or initials, name, code and terms
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
        decoration: Brand.tile(radius: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _avatar(data),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    data.name ?? '',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Brand.text,
                        height: 1.25),
                  ),
                  const SizedBox(height: 4),
                  Row(children: [
                    if ((data.code ?? '').toString().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Text('${data.code}',
                            style: const TextStyle(
                                fontSize: 12.5, color: Brand.muted)),
                      ),
                    BillModeChip(data.paymentTerms?.toString()),
                  ]),
                  if ((data.address ?? '').toString().trim().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      '${data.address}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, color: Brand.muted),
                    ),
                  ],
                  if ((data.contactNumber ?? '').toString().trim().isNotEmpty)
                    Text(
                      '${data.contactNumber}',
                      style: const TextStyle(fontSize: 12.5, color: Brand.muted),
                    ),
                  if (showFields)
                    Text(
                      'Building: ${data.building ?? 'N/A'}  ·  Flat: ${data.flatNo ?? 'N/A'}',
                      style: const TextStyle(fontSize: 12.5, color: Brand.muted),
                    ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Directions',
              onPressed: _openMapScreen,
              icon: const Icon(Icons.near_me_rounded, color: Brand.accent, size: 22),
            ),
          ],
        ),
      ),
    );
  }

  Widget _avatar(Data data) {
    final name = (data.name ?? '').trim();
    final initials = name.isEmpty
        ? '?'
        : name
            .split(RegExp(r'\s+'))
            .where((w) => w.isNotEmpty && RegExp(r'[A-Za-z0-9]').hasMatch(w[0]))
            .take(2)
            .map((w) => w[0].toUpperCase())
            .join();
    final fallback = Container(
      color: const Color(0xFFECEBFD),
      alignment: Alignment.center,
      child: Text(initials.isEmpty ? '?' : initials,
          style: const TextStyle(
              color: Brand.ink, fontWeight: FontWeight.w700, fontSize: 15)),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        width: 46,
        height: 46,
        child: (data.img != null && data.img!.isNotEmpty && data.img != 'defalut.jpg')
            ? Image.network(
                '${RestDatasource().Product_URL}/uploads/customer/${data.img}',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Image.network(
                  '${RestDatasource().BASE_URL}/uploads/customer/${data.img}',
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => fallback,
                ),
              )
            : fallback,
      ),
    );
  }

  Future<StoreDetail?> fetchStoreDetail() async {
    final url = Uri.parse(
        '${RestDatasource().BASE_URL}/api/get_store_detail?store_id=${AppState().storeId}');

    try {
      final response = await http.get(url);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['company_id'] == 5) {
          setState(() {
            showFields = true;
          });
        } else {
          setState(() {
            showFields = false;
          });
        }
        return StoreDetail.fromJson(data);
      } else {
        print('Failed to fetch data: ${response.statusCode}');
        return null;
      }
    } catch (e) {
      print('Error: $e');
      return null;
    }
  }

  /// Loads the shops of the user's route. One load at a time; a failed load
  /// keeps the list already shown and offers Retry; tries twice more on its own.
  Future<void> getCustomerDetails() {
    return _loading ??= _loadCustomers().whenComplete(() => _loading = null);
  }

  Future<void> _loadCustomers() async {
    if (mounted && _loadError != null) setState(() => _loadError = null);
    String? error;
    for (var attempt = 0; attempt < 3; attempt++) {
      if (attempt > 0) {
        await Future.delayed(Duration(seconds: attempt * 2));
        if (!mounted) return;
      }
      error = null;
      try {
        // the home page may not have loaded the route yet
        if (!await SessionGuard.ensureRoute()) {
          error = 'Your route is not loaded yet.';
          continue;
        }
        final api = RestDatasource();
        final dynamic resJson = await api.getDetails(
            '/api/get_customer?store_id=${AppState().storeId}&route_id=${AppState().routeId}',
            AppState().token);

        if (resJson is Map && resJson['data'] is List) {
          final list = resJson['data'] as List;
          if (list.isEmpty) {
            // a real empty route (the server answered)
            if (mounted) {
              setState(() {
                customer = CustomerData(data: []);
                CustomersDataScreen.loadedCustomerList = [];
                filteredCustomers = [];
                _nodata = true;
                _initDone = true;
                _loadError = null;
              });
            }
            return;
          }
          customer = CustomerData.fromJson(Map<String, dynamic>.from(resJson));
          CustomersDataScreen.loadedCustomerList = customer.data ?? [];
          if (mounted) {
            setState(() {
              filteredCustomers = searchQuery.isNotEmpty
                  ? (customer.data ?? []).where((c) {
                      return (c.name?.toLowerCase() ?? '')
                          .contains(searchQuery.toLowerCase());
                    }).toList()
                  : (customer.data ?? []);
              _nodata = false;
              _initDone = true;
              _loadError = null;
            });
          }
          return;
        }
        final msgs = (resJson is Map) ? resJson['messages'] : null;
        error = (msgs is List && msgs.isNotEmpty)
            ? msgs.first.toString()
            : 'Could not load shops.';
      } catch (e) {
        error = 'Could not load shops. Check the internet connection.';
      }
    }
    if (!mounted) return;
    setState(() {
      _loadError = error;
      _initDone = true;
      // keep the list already on screen; with nothing to show, the banner says why
      _nodata = false;
      if ((customer.data ?? []).isEmpty) {
        customer = CustomerData(data: []);
        filteredCustomers = [];
      }
    });
  }
}
