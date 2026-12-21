import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';
import 'package:image_picker/image_picker.dart';

import '../app_theme.dart';
import '../models.dart';
import '../services/gemini_vision_service.dart';
import '../store.dart';

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({required this.store, super.key});

  final ScanBentaStore store;

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen>
    with TickerProviderStateMixin {
  final GeminiVisionService _visionService = GeminiVisionService();
  final ImagePicker _imagePicker = ImagePicker();
  final BarcodeScanner _barcodeScanner =
      BarcodeScanner(formats: [BarcodeFormat.all]);
  late final AnimationController _laserController;

  CameraController? _cameraController;
  Timer? _scanTimer;
  Product? _product;
  bool _cameraReady = false;
  bool _busy = false;
  bool _flashOn = false;
  String? _cameraError;
  String _status = 'Center a barcode or product in the frame';
  DateTime _nextAiAttempt = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _laserController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw StateError('No camera was found.');
      final backCamera = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        backCamera,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      _cameraController = controller;
      await controller.initialize();
      if (!mounted) return;
      setState(() {
        _cameraReady = true;
        _cameraError = null;
      });
      unawaited(_scanCurrentFrame());
      _scanTimer = Timer.periodic(
        const Duration(seconds: 2),
        (_) => _scanCurrentFrame(),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _cameraError = error is CameraException
            ? 'Allow camera access in Android settings to start scanning.'
            : error.toString().replaceFirst('Bad state: ', '');
      });
    }
  }

  Future<void> _scanCurrentFrame() async {
    final controller = _cameraController;
    if (!mounted ||
        controller == null ||
        !controller.value.isInitialized ||
        _busy ||
        _product != null) {
      return;
    }

    _busy = true;
    try {
      final photo = await controller.takePicture();
      await _inspectImage(photo.path);
    } catch (error) {
      if (error is CameraException && mounted && _product == null) {
        _setStatus('Hold the product steady and try again');
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> _inspectImage(String path) async {
    final barcodes = await _barcodeScanner.processImage(
      InputImage.fromFilePath(path),
    );
    final barcode = barcodes
        .map((value) => value.rawValue?.trim() ?? '')
        .firstWhere((value) => value.isNotEmpty, orElse: () => '');

    if (barcode.isNotEmpty) {
      final savedProduct = widget.store.findByBarcode(barcode);
      if (savedProduct != null) {
        _showProduct(savedProduct);
        return;
      }
    }

    await _identifyWithGemini(path, barcode);
  }

  Future<void> _identifyWithGemini(String path, String barcode) async {
    if (!_visionService.isConfigured) {
      if (barcode.isNotEmpty) {
        _setStatus('Barcode $barcode is not in your saved products yet');
      } else {
        _setStatus('Ready to scan. Add a Gemini API key for photo recognition.');
      }
      return;
    }
    if (DateTime.now().isBefore(_nextAiAttempt)) return;

    try {
      final candidate = await _visionService.identify(File(path));
      if (candidate == null) return;
      final recognizedBarcode = barcode.isNotEmpty ? barcode : candidate.barcode;
      final savedProduct = recognizedBarcode.isNotEmpty
          ? widget.store.findByBarcode(recognizedBarcode)
          : null;
      if (savedProduct != null) {
        _showProduct(savedProduct);
        return;
      }
      final match = widget.store.matchCandidate(
        name: candidate.name,
        brand: candidate.brand,
        size: candidate.size,
      );
      final product = match ??
          Product(
            id: 'scan-${DateTime.now().microsecondsSinceEpoch}',
            name: candidate.name,
            brand: candidate.brand,
            size: candidate.size,
            price: 0,
            barcode: recognizedBarcode,
          );
      _showProduct(product);
    } catch (_) {
      _nextAiAttempt = DateTime.now().add(const Duration(seconds: 20));
      _setStatus('Photo recognition is unavailable. Try a clear barcode.');
    }
  }

  void _showProduct(Product product) {
    if (!mounted) return;
    setState(() {
      _product = product;
      _status = 'Product detected';
    });
    unawaited(SystemSound.play(SystemSoundType.alert));
    unawaited(HapticFeedback.mediumImpact());
  }

  void _setStatus(String status) {
    if (!mounted || _product != null || _status == status) return;
    setState(() => _status = status);
  }

  Future<void> _toggleFlash() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;
    try {
      final turnOn = !_flashOn;
      await controller.setFlashMode(turnOn ? FlashMode.torch : FlashMode.off);
      if (mounted) setState(() => _flashOn = turnOn);
    } catch (_) {
      _showMessage('Flashlight is not available on this camera.');
    }
  }

  Future<void> _pickFromGallery() async {
    _scanTimer?.cancel();
    try {
      final image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1800,
        imageQuality: 90,
      );
      if (image != null && mounted) await _inspectImage(image.path);
    } catch (_) {
      _showMessage('Could not open that image.');
    } finally {
      if (mounted && _product == null) {
        _scanTimer = Timer.periodic(
          const Duration(seconds: 2),
          (_) => _scanCurrentFrame(),
        );
      }
    }
  }

  Future<Product?> _editProduct(Product product) async {
    final name = TextEditingController(text: product.name);
    final brand = TextEditingController(text: product.brand);
    final size = TextEditingController(text: product.size);
    final price = TextEditingController(
      text: product.price == 0 ? '' : product.price.toStringAsFixed(2),
    );
    final barcode = TextEditingController(text: product.barcode);

    final edited = await showDialog<Product>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit product'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Product name'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: brand,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Brand'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: size,
                decoration: const InputDecoration(labelText: 'Size'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: price,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Price',
                  prefixText: '₱ ',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: barcode,
                decoration: const InputDecoration(labelText: 'Barcode'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final parsedPrice = double.tryParse(price.text.trim()) ?? 0;
              if (name.text.trim().isEmpty || parsedPrice <= 0) return;
              Navigator.pop(
                context,
                product.copyWith(
                  name: name.text.trim(),
                  brand: brand.text.trim(),
                  size: size.text.trim(),
                  price: parsedPrice,
                  barcode: barcode.text.trim(),
                ),
              );
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    name.dispose();
    brand.dispose();
    size.dispose();
    price.dispose();
    barcode.dispose();
    return edited;
  }

  Future<void> _addToList() async {
    var product = _product;
    if (product == null) return;
    if (product.price <= 0) {
      final edited = await _editProduct(product);
      if (edited == null) return;
      product = edited;
    }
    await widget.store.addToCart(product);
    if (!mounted) return;
    setState(() {
      _product = null;
      _status = 'Center a barcode or product in the frame';
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${product.name} added to the list'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _scanAgain() {
    setState(() {
      _product = null;
      _status = 'Center a barcode or product in the frame';
      _nextAiAttempt = DateTime.fromMillisecondsSinceEpoch(0);
    });
    if (_scanTimer == null || !_scanTimer!.isActive) {
      _scanTimer = Timer.periodic(
        const Duration(seconds: 2),
        (_) => _scanCurrentFrame(),
      );
    }
    unawaited(_scanCurrentFrame());
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  void dispose() {
    _scanTimer?.cancel();
    _cameraController?.dispose();
    _barcodeScanner.close();
    _laserController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        _buildCameraLayer(),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0x990C1725),
                Color(0x000C1725),
                Color(0x220C1725),
              ],
              stops: [0, 0.42, 1],
            ),
          ),
        ),
        _buildTopBar(),
        if (_cameraError == null) _buildScannerFrame(),
        if (_cameraError != null) _buildCameraError(),
        _buildProductPanel(),
      ],
    );
  }

  Widget _buildCameraLayer() {
    final controller = _cameraController;
    if (!_cameraReady || controller == null || !controller.value.isInitialized) {
      return const ColoredBox(color: Color(0xFF1E2935));
    }
    return Positioned.fill(child: CameraPreview(controller));
  }

  Widget _buildTopBar() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 7, 18, 0),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _LiveDot(),
                    SizedBox(width: 7),
                    Text(
                      'LIVE SCAN',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        letterSpacing: 1,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              _CameraActionButton(
                icon: _flashOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                label: 'Flashlight',
                onTap: _toggleFlash,
              ),
              const SizedBox(width: 9),
              _CameraActionButton(
                icon: Icons.photo_library_outlined,
                label: 'Gallery',
                onTap: _pickFromGallery,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildScannerFrame() {
    return Center(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = math.min(318.0, constraints.maxWidth - 48);
          return SizedBox(
            width: width,
            height: 220,
            child: AnimatedBuilder(
              animation: _laserController,
              builder: (context, child) => Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: AppColors.green.withValues(alpha: 0.96),
                        width: 2.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.green.withValues(alpha: 0.12),
                          blurRadius: 24,
                          spreadRadius: 3,
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    top: 19 + (165 * _laserController.value),
                    child: Container(
                      height: 2,
                      decoration: BoxDecoration(
                        color: const Color(0xFF91F3AA),
                        borderRadius: BorderRadius.circular(2),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.green.withValues(alpha: 0.7),
                            blurRadius: 13,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Positioned(
                    left: -4,
                    right: -4,
                    top: -4,
                    bottom: -4,
                    child: _CornerMarks(),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCameraError() {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 28),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.camera_alt_outlined, color: AppColors.green, size: 32),
            const SizedBox(height: 12),
            const Text(
              'Camera access needed',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 7),
            Text(
              _cameraError ?? 'Allow camera access to start scanning.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 15),
            ElevatedButton.icon(
              onPressed: () {
                setState(() => _cameraError = null);
                _initializeCamera();
              },
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductPanel() {
    final product = _product;
    return Positioned(
      left: 15,
      right: 15,
      bottom: 15,
      child: SafeArea(
        top: false,
        child: AnimatedSize(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          child: Container(
            padding: const EdgeInsets.fromLTRB(19, 17, 19, 18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(25),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.15),
                  blurRadius: 30,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: product == null
                ? _waitingPanel()
                : _productPanel(product),
          ),
        ),
      ),
    );
  }

  Widget _waitingPanel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            const _LiveDot(),
            const SizedBox(width: 8),
            const Text(
              'SCANNER READY',
              style: TextStyle(
                color: AppColors.green,
                fontSize: 10,
                letterSpacing: 1,
                fontWeight: FontWeight.w800,
              ),
            ),
            const Spacer(),
            Text(
              widget.store.cart.isEmpty
                  ? 'Every 2 seconds'
                  : '${widget.store.cartQuantity} in list',
              style: const TextStyle(color: AppColors.muted, fontSize: 10),
            ),
          ],
        ),
        const SizedBox(height: 10),
        const Text(
          'Point at a product',
          style: TextStyle(
            color: AppColors.navy,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _status,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: AppColors.muted, fontSize: 11),
        ),
        const SizedBox(height: 15),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _scanAgain,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Scan again'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.green,
              side: const BorderSide(color: Color(0xFFB7E4C5)),
              minimumSize: const Size(48, 46),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _productPanel(Product product) {
    final subtitle = [product.brand, product.size]
        .where((value) => value.isNotEmpty)
        .join('  ·  ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              width: 29,
              height: 29,
              decoration: BoxDecoration(
                color: const Color(0xFFEAF6EE),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.check_rounded,
                color: AppColors.green,
                size: 19,
              ),
            ),
            const SizedBox(width: 9),
            const Expanded(
              child: Text(
                'PRODUCT FOUND',
                style: TextStyle(
                  color: AppColors.green,
                  fontSize: 10,
                  letterSpacing: 1,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            IconButton(
              onPressed: () async {
                final edited = await _editProduct(product);
                if (edited != null && mounted) {
                  setState(() => _product = edited);
                }
              },
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.edit_outlined, size: 18),
              color: AppColors.muted,
              tooltip: 'Edit product details',
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          product.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.navy,
            fontSize: 22,
            height: 1.12,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
          ),
        ),
        if (subtitle.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(color: AppColors.muted, fontSize: 11),
          ),
        ],
        const SizedBox(height: 9),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            const Text(
              'PRICE',
              style: TextStyle(
                color: AppColors.muted,
                fontSize: 9,
                letterSpacing: 1,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            Text(
              product.price <= 0 ? 'Set price' : formatMoney(product.price),
              style: const TextStyle(
                color: AppColors.green,
                fontSize: 21,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _scanAgain,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.green,
                  side: const BorderSide(color: Color(0xFFB7E4C5)),
                  minimumSize: const Size(48, 47),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text('Scan again'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _addToList,
                icon: const Icon(Icons.add_rounded, size: 19),
                label: const Text('Add to list'),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(48, 47),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _LiveDot extends StatelessWidget {
  const _LiveDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 7,
      height: 7,
      decoration: const BoxDecoration(
        color: AppColors.green,
        shape: BoxShape.circle,
      ),
    );
  }
}

class _CameraActionButton extends StatelessWidget {
  const _CameraActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      button: true,
      child: Material(
        color: Colors.black.withValues(alpha: 0.32),
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 42,
            height: 42,
            child: Icon(icon, color: Colors.white, size: 20),
          ),
        ),
      ),
    );
  }
}

class _CornerMarks extends StatelessWidget {
  const _CornerMarks();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _CornerPainter());
  }
}

class _CornerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const length = 24.0;
    const radius = 22.0;
    final paint = Paint()
      ..color = const Color(0xFF9BF0B1)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final corners = <Path>[
      Path()
        ..moveTo(0, radius + length)
        ..lineTo(0, radius)
        ..quadraticBezierTo(0, 0, radius, 0)
        ..lineTo(radius + length, 0),
      Path()
        ..moveTo(size.width - radius - length, 0)
        ..lineTo(size.width - radius, 0)
        ..quadraticBezierTo(size.width, 0, size.width, radius)
        ..lineTo(size.width, radius + length),
      Path()
        ..moveTo(0, size.height - radius - length)
        ..lineTo(0, size.height - radius)
        ..quadraticBezierTo(0, size.height, radius, size.height)
        ..lineTo(radius + length, size.height),
      Path()
        ..moveTo(size.width - radius - length, size.height)
        ..lineTo(size.width - radius, size.height)
        ..quadraticBezierTo(size.width, size.height, size.width, size.height - radius)
        ..lineTo(size.width, size.height - radius - length),
    ];
    for (final path in corners) {
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}