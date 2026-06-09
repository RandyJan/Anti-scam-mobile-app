import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';

class MapTrackingScreen extends StatefulWidget {
  final String inviteId;
  final String currentUserEmail;
  final String otherUserEmail;

  const MapTrackingScreen({
    super.key,
    required this.inviteId,
    required this.currentUserEmail,
    required this.otherUserEmail,
  });

  @override
  State<MapTrackingScreen> createState() => _MapTrackingScreenState();
}

class _MapTrackingScreenState extends State<MapTrackingScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  GoogleMapController? _mapController;
  StreamSubscription<Position>? _positionStream;
  StreamSubscription<DocumentSnapshot>? _trackingListener;
  bool _isInsideHeatZone = false;
  DateTime? _lastHeatWarning;
  static const Duration _warningCooldown = Duration(minutes: 2);

  LatLng? _myLocation;
  LatLng? _otherLocation;

  String? _distance;
  String? _duration;
  File? proofImage1;
  File? proofImage2;
  bool isUploadingReport = false;

  final _reportTitleController = TextEditingController();
  final _reportDescriptionController = TextEditingController();
  final picker = ImagePicker();
  final supabase = Supabase.instance.client;

  Set<Polyline> _polylines = {};
  Set<Circle> _reportCircles = {};
  StreamSubscription<QuerySnapshot>? _reportsListener;

  final String _apiKey = "AIzaSyAaYDQup2rfozqRosFqkLvvAmTNLLfhPMQ";
  void showReportDialog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => Padding(
        padding: EdgeInsets.only(
            left: 16,
            right: 16,
            bottom: MediaQuery.of(context).viewInsets.bottom + 16,
            top: 16),
        child: SingleChildScrollView(
          child: Column(
            children: [
              const Text("Report Scam",
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              TextField(
                controller: _reportTitleController,
                decoration: const InputDecoration(
                    labelText: "Scam Type / Title",
                    border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _reportDescriptionController,
                maxLines: 4,
                decoration: const InputDecoration(
                    labelText: "Describe what happened",
                    border: OutlineInputBorder()),
              ),
              const SizedBox(height: 16),
              const Text("Upload 2 proof images"),
              const SizedBox(height: 8),
              Row(
                children: [
                  _imageBox(proofImage1, "Proof 1", () => pickReportImage(1)),
                  const SizedBox(width: 12),
                  _imageBox(proofImage2, "Proof 2", () => pickReportImage(2)),
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: isUploadingReport ? null : submitReport,
                  child: isUploadingReport
                      ? const CircularProgressIndicator()
                      : const Text("Submit Report"),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }

  Widget _imageBox(File? image, String label, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 120,
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey),
            borderRadius: BorderRadius.circular(12),
            image: image != null
                ? DecorationImage(image: FileImage(image), fit: BoxFit.cover)
                : null,
          ),
          child: image == null
              ? const Icon(Icons.add_a_photo, size: 40)
              : null,
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _startPublishingLocation();
    _listenToTrackingDoc();
    _listenToReports();
  }
  bool _isInsideAnyHeatZone(LatLng position) {
    for (final circle in _reportCircles) {
      final distance = Geolocator.distanceBetween(
        position.latitude,
        position.longitude,
        circle.center.latitude,
        circle.center.longitude,
      );

      if (distance <= circle.radius) {
        return true;
      }
    }
    return false;
  }


  /// Publish current user’s location
  Future<void> _startPublishingLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }
    if (permission == LocationPermission.deniedForever) return;

    _positionStream = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
      ),
    ).listen((Position pos) {
      final latLng = LatLng(pos.latitude, pos.longitude);
      setState(() => _myLocation = latLng);

      final now = DateTime.now();
      final insideHeatZone = _isInsideAnyHeatZone(latLng);

      if (insideHeatZone && !_isInsideHeatZone) {
        if (_lastHeatWarning == null ||
            now.difference(_lastHeatWarning!) > _warningCooldown) {
          _lastHeatWarning = now;
          _showHeatZoneWarning();
        }
      }

      _isInsideHeatZone = insideHeatZone;


      _firestore.collection('tracking').doc(widget.inviteId).set({
        'users': {
          widget.currentUserEmail: {
            'lat': pos.latitude,
            'lng': pos.longitude,
            'updatedAt': FieldValue.serverTimestamp(),
          }
        },
        'active': true,
      }, SetOptions(merge: true));
    });
  }
  Future<void> pickReportImage(int index) async {
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked != null) {
      setState(() {
        if (index == 1) {
          proofImage1 = File(picked.path);
        } else {
          proofImage2 = File(picked.path);
        }
      });
    }
  }
  Future<void> submitReport() async {
    if (_reportTitleController.text.isEmpty ||
        _reportDescriptionController.text.isEmpty ||
        proofImage1 == null || proofImage2 == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Fill all fields and upload 2 images")),
      );
      return;
    }

    setState(() => isUploadingReport = true);

    try {
      final reportId = DateTime.now().millisecondsSinceEpoch.toString();

      final url1 = await uploadReportImage(proofImage1!, reportId, 1);
      final url2 = await uploadReportImage(proofImage2!, reportId, 2);

      final response = await supabase.from('reports').insert({
        'reporter': widget.currentUserEmail,
        'reported': widget.otherUserEmail,
        'title': _reportTitleController.text,
        'description': _reportDescriptionController.text,
        'proof_images': [url1, url2],
        'reported_last_location': _otherLocation != null
            ? {
          'lat': _otherLocation!.latitude,
          'lng': _otherLocation!.longitude,
        }
            : null,
        'status': 'pending',
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("test")),
      );

      if (response.error != null) {
        throw response.error!;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Report submitted successfully")),
      );

      Navigator.pop(context);
      proofImage1 = null;
      proofImage2 = null;
      _reportTitleController.clear();
      _reportDescriptionController.clear();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Failed to submit report: $e")),
      );
    } finally {
      setState(() => isUploadingReport = false);
    }
  }

  /// Listen for both users’ locations
  void _listenToTrackingDoc() {
    final docRef = _firestore.collection('tracking').doc(widget.inviteId);

    _trackingListener = docRef.snapshots().listen((snapshot) async {
      if (!snapshot.exists) return; // don't auto-close if doc exists

      final data = snapshot.data() as Map<String, dynamic>?;
      if (data == null) return;

      // if session ended
      if (data['active'] == false) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Session has ended")),
          );
          Navigator.pop(context);
        }
        return;
      }

      final users = data['users'] as Map<String, dynamic>?;
      if (users == null) return;

      setState(() {
        final me = users[widget.currentUserEmail] as Map<String, dynamic>?;
        if (me != null && me['lat'] != null && me['lng'] != null) {
          _myLocation = LatLng(
            (me['lat'] as num).toDouble(),
            (me['lng'] as num).toDouble(),
          );
        }

        final other = users[widget.otherUserEmail] as Map<String, dynamic>?;
        if (other != null && other['lat'] != null && other['lng'] != null) {
          _otherLocation = LatLng(
            (other['lat'] as num).toDouble(),
            (other['lng'] as num).toDouble(),
          );
        }
      });

      if (_myLocation != null && _otherLocation != null) {
        await _updateDistanceAndPolyline(_myLocation!, _otherLocation!);
        _fitToUsers();
      }
    });
  }
  void _listenToReports() {
    _reportsListener = FirebaseFirestore.instance
        .collection("reports")
        .where("status", isEqualTo: "verified") // only verified reports
        .snapshots()
        .listen((snapshot) {
      final circles = <Circle>{};

      for (final doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;

        final location = data['reported_last_location'];
        if (location == null) continue;

        final lat = (location['lat'] as num).toDouble();
        final lng = (location['lng'] as num).toDouble();

        circles.add(
          Circle(
            circleId: CircleId(doc.id),
            center: LatLng(lat, lng),
            radius: 200, // meters
            fillColor: Colors.red.withOpacity(0.35),
            strokeColor: Colors.red,
            strokeWidth: 2,
          ),
        );
      }

      setState(() {
        _reportCircles = circles;
      });
    });
  }

  void _showHeatZoneWarning() {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Colors.red.shade700,
        duration: const Duration(seconds: 5),
        content: const Row(
          children: [
            Icon(Icons.warning, color: Colors.white),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                "⚠️ Warning: You have entered a reported scam / danger area.",
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }


  /// Fit both users inside camera bounds
  void _fitToUsers() {
    if (_mapController == null || _myLocation == null || _otherLocation == null) return;

    LatLngBounds bounds = LatLngBounds(
      southwest: LatLng(
        _myLocation!.latitude < _otherLocation!.latitude
            ? _myLocation!.latitude
            : _otherLocation!.latitude,
        _myLocation!.longitude < _otherLocation!.longitude
            ? _myLocation!.longitude
            : _otherLocation!.longitude,
      ),
      northeast: LatLng(
        _myLocation!.latitude > _otherLocation!.latitude
            ? _myLocation!.latitude
            : _otherLocation!.latitude,
        _myLocation!.longitude > _otherLocation!.longitude
            ? _myLocation!.longitude
            : _otherLocation!.longitude,
      ),
    );

    _mapController!.animateCamera(CameraUpdate.newLatLngBounds(bounds, 80));
  }

  /// Report user to Firestore
  Future<void> _reportUser() async {
    try {
      await FirebaseFirestore.instance.collection("reports").add({
        "reporter": widget.currentUserEmail,
        "reported": widget.otherUserEmail,
        "timestamp": FieldValue.serverTimestamp(),
        "reported_last_location": _otherLocation != null
            ? {
          "lat": _otherLocation!.latitude,
          "lng": _otherLocation!.longitude,
        }
            : null,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Report submitted successfully")),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to report user: $e")),
        );
      }
    }
  }

  void _showDetailedReportDialog() {
    final TextEditingController detailsController = TextEditingController();
    List<File> selectedImages = [];

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text("Report Scam"),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: detailsController,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: "Describe the scam",
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),

                    ElevatedButton.icon(
                      icon: const Icon(Icons.photo),
                      label: const Text("Add Proof Image"),
                      onPressed: () async {
                        final picker = ImagePicker();
                        final picked = await picker.pickImage(
                          source: ImageSource.gallery,
                        );

                        if (picked != null) {
                          setDialogState(() {
                            selectedImages.add(File(picked.path));
                          });
                        }
                      },
                    ),

                    const SizedBox(height: 8),
                    Text("Images selected: ${selectedImages.length}/2"),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text("Cancel"),
                ),
                ElevatedButton(
                  onPressed: selectedImages.length == 2 &&
                      detailsController.text.isNotEmpty
                      ? () async {
                    Navigator.pop(context);
                    await _submitDetailedReport(
                      detailsController.text,
                      selectedImages,
                    );
                  }
                      : null,
                  child: const Text("Submit Report"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// End session for both users
  Future<void> _endSession() async {
    try {
      await _firestore.collection("tracking").doc(widget.inviteId).set(
        {'active': false},
        SetOptions(merge: true),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Session ended")),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to end session: $e")),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final markers = <Marker>{};

    if (_myLocation != null) {
      markers.add(Marker(
        markerId: MarkerId(widget.currentUserEmail),
        position: _myLocation!,
        infoWindow: const InfoWindow(title: 'You'),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
      ));
    }

    if (_otherLocation != null) {
      markers.add(Marker(
        markerId: MarkerId(widget.otherUserEmail),
        position: _otherLocation!,
        infoWindow: InfoWindow(title: widget.otherUserEmail),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
      ));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text("Live Tracking"),
        actions: [
          IconButton(
            icon: const Icon(Icons.stop_circle, color: Colors.red),
            tooltip: "End Session",
            onPressed: _endSession,
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == "report") {
                _showDetailedReportDialog();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: "report",
                child: Text("Report User"),
              ),
            ],
          ),
        ],
      ),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: _myLocation ?? const LatLng(14.5995, 120.9842),
              zoom: 14,
            ),
            markers: markers,
            polylines: _polylines,
            circles: _reportCircles,
            onMapCreated: (controller) {
              _mapController = controller;
              Future.delayed(const Duration(milliseconds: 300), _fitToUsers);
            },
            myLocationEnabled: true,
          ),
          if (_distance != null && _duration != null)
            Positioned(
              top: 16,
              left: 16,
              right: 16,
              child: Card(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    "Distance to ${widget.otherUserEmail}: $_distance • ETA: $_duration",
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Fetch distance, duration, and polyline from Directions API
  Future<void> _updateDistanceAndPolyline(LatLng origin, LatLng destination) async {
    final url =
        'https://maps.googleapis.com/maps/api/directions/json'
        '?origin=${origin.latitude},${origin.longitude}'
        '&destination=${destination.latitude},${destination.longitude}'
        '&mode=driving'
        '&key=$_apiKey';

    try {
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['routes'] != null && data['routes'].isNotEmpty) {
          final route = data['routes'][0];
          final leg = route['legs'][0];

          setState(() {
            _distance = leg['distance']['text'];
            _duration = leg['duration']['text'];
            _polylines = {
              Polyline(
                polylineId: const PolylineId("route"),
                points: _decodePolyline(route['overview_polyline']['points']),
                color: Colors.blue,
                width: 5,
              ),
            };
          });
        } else {
          setState(() {
            _distance = null;
            _duration = null;
            _polylines = {};
          });
        }
      } else {
        debugPrint("Directions API error: ${response.body}");
      }
    } catch (e) {
      debugPrint("Error fetching directions: $e");
    }
  }

  Future<void> _submitDetailedReport(
      String details,
      List<File> images,
      ) async {
    try {
      final reportRef =
      FirebaseFirestore.instance.collection("reports").doc();

      List<String> imageUrls = [];

      for (int i = 0; i < images.length; i++) {
        final url = await uploadReportImage(
          images[i],
          reportRef.id,
          i + 1,
        );
        imageUrls.add(url);
      }

      await reportRef.set({
        "reporter": widget.currentUserEmail,
        "reported": widget.otherUserEmail,
        "status":"pending",
        "details": details,
        "proof_images": imageUrls,
        "timestamp": FieldValue.serverTimestamp(),
        "reported_last_location": _otherLocation != null
            ? {
          "lat": _otherLocation!.latitude,
          "lng": _otherLocation!.longitude,
        }
            : null,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Report submitted successfully")),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to submit report: $e")),
        );
      }
    }
  }



  Future<String> uploadReportImage(
      File file,
      String reportId,
      int index,
      ) async {
    const bucket = 'report_proofs'; // make sure this bucket exists

    final path = '${reportId}_proof_$index.jpg';

    await supabase.storage.from(bucket).upload(
      path,
      file,
      fileOptions: const FileOptions(upsert: true),
    );

    return supabase.storage.from(bucket).getPublicUrl(path);
  }

  /// Decode encoded polyline into LatLng list
  List<LatLng> _decodePolyline(String encoded) {
    List<LatLng> polyline = [];
    int index = 0, len = encoded.length;
    int lat = 0, lng = 0;

    while (index < len) {
      int b, shift = 0, result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlat = ((result & 1) != 0) ? ~(result >> 1) : (result >> 1);
      lat += dlat;

      shift = 0;
      result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlng = ((result & 1) != 0) ? ~(result >> 1) : (result >> 1);
      lng += dlng;

      polyline.add(LatLng(lat / 1E5, lng / 1E5));
    }

    return polyline;
  }

  @override
  void dispose() {
    _positionStream?.cancel();
    _trackingListener?.cancel();
    _mapController?.dispose();
    _reportsListener?.cancel();
    super.dispose();
  }
}
