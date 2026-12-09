import 'dart:convert';
import 'package:flutter/material.dart';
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
      child: Card(
        elevation: 3,
        margin: const EdgeInsets.symmetric(vertical: 2, horizontal: 0),
        child: Container(
          width: SizeConfig.blockSizeHorizontal * 90,
          decoration: const BoxDecoration(
            color: AppConfig.backgroundColor,
            borderRadius: BorderRadius.all(Radius.circular(10)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(5.0),
            child: Row(
              children: [
                SizedBox(
                  width: 50,
                  height: 50,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(15.0),
         // AFTER
                child: (data.img != null && data.img!.isNotEmpty)
    ? Image.network(
        '${RestDatasource().Product_URL}/uploads/customer/${data.img}',
        fit: BoxFit.cover,
        filterQuality: FilterQuality.high,
        errorBuilder: (context, error, stackTrace) {
          return Image.network(
            '${RestDatasource().BASE_URL}/uploads/customer/${data.img}',
            fit: BoxFit.cover,
            filterQuality: FilterQuality.high,
            errorBuilder: (context, error, stackTrace) {
              return Image.asset('Assets/Images/no_image.jpg', fit: BoxFit.cover);
            },
          );
        },
      )
    : Image.asset('Assets/Images/no_image.jpg', fit: BoxFit.cover),
                  ),
                ),
                CommonWidgets.horizontalSpace(3),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: SizeConfig.blockSizeHorizontal * 80,
                      child: Text(
                        (data.name ?? '').toUpperCase(),
                        style: TextStyle(
                            fontSize: AppConfig.paragraphSize,
                            fontWeight: AppConfig.headLineWeight),
                      ),
                    ),
                    SizedBox(
                      width: SizeConfig.blockSizeHorizontal * 70,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: SizeConfig.blockSizeHorizontal * 60,
                            child: Text(
                              'Address:${data.address ?? ''}',
                              style: TextStyle(
                                  fontSize: AppConfig.textCaption3Size),
                            ),
                          ),
                          const Spacer(),
                          GestureDetector(
                            onTap: _openMapScreen,
                            child: Image.asset(
                              'Assets/Images/vecteezy_google-maps-icon_16716478.png',
                              fit: BoxFit.cover,
                              height: 18,
                            ),
                          )
                        ],
                      ),
                    ),
                    Text(
                      'Contact:${data.contactNumber}',
                      style: TextStyle(fontSize: AppConfig.textCaption3Size),
                    ),
                    Visibility(
                      visible: showFields,
                      child: Column(
                        children: [
                          SizedBox(
                            width: SizeConfig.blockSizeHorizontal * 72,
                            child: Text(
                              'Building: ${data.building ?? 'N/A'}',
                              style: TextStyle(
                                  fontSize: AppConfig.textCaption3Size),
                            ),
                          ),
                          SizedBox(
                            width: SizeConfig.blockSizeHorizontal * 72,
                            child: Text(
                              'Flat Number: ${data.flatNo ?? 'N/A'}',
                              style: TextStyle(
                                  fontSize: AppConfig.textCaption3Size),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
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
