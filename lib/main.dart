import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:typed_data';
import 'dart:io';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_view/photo_view.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  try {
    final cameras = await availableCameras();
    runApp(MyApp(cameras: cameras));
  } catch (e) {
    runApp(MyApp(cameras: []));
  }
}

class MyApp extends StatelessWidget {
  final List<CameraDescription> cameras;
  
  const MyApp({Key? key, required this.cameras}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Dino Capture',
      theme: ThemeData(
        primarySwatch: Colors.green,
      ),
      home: cameras.isNotEmpty 
          ? DinoCaptureScreen(cameras: cameras)
          : const CameraErrorScreen(),
    );
  }
}

class CameraErrorScreen extends StatelessWidget {
  const CameraErrorScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.camera_alt, size: 80, color: Colors.white),
            const SizedBox(height: 20),
            const Text(
              'Caméra non disponible',
              style: TextStyle(color: Colors.white, fontSize: 18),
            ),
          ],
        ),
      ),
    );
  }
}

class DinoCaptureScreen extends StatefulWidget {
  final List<CameraDescription> cameras;
  
  const DinoCaptureScreen({Key? key, required this.cameras}) : super(key: key);

  @override
  State<DinoCaptureScreen> createState() => _DinoCaptureScreenState();
}

class _DinoCaptureScreenState extends State<DinoCaptureScreen> {
  late CameraController _controller;
  bool _isCameraReady = false;
  bool _dinoVisible = false;
  Timer? _detectionTimer;
  double _dinoScale = 1.0;
  double _dinoRotation = 0.0;
  GlobalKey _cameraKey = GlobalKey();
  List<File> _capturedImages = [];
  bool _showGallery = false;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
    _startDinoDetection();
    _loadCapturedImages();
  }

  Future<void> _initializeCamera() async {
    try {
      _controller = CameraController(
        widget.cameras.first,
        ResolutionPreset.high,
      );

      await _controller.initialize();
      
      if (!mounted) return;
      
      setState(() {
        _isCameraReady = true;
      });

    } catch (e) {
      print('Erreur caméra: $e');
    }
  }

  void _startDinoDetection() {
    Timer(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() {
          _dinoVisible = true;
          _animateDino();
        });
      }
    });
  }

  void _animateDino() {
    Timer.periodic(const Duration(milliseconds: 100), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      
      setState(() {
        _dinoScale = 1.0 + 0.05 * math.sin(DateTime.now().millisecondsSinceEpoch / 300.0);
        _dinoRotation = 0.05 * math.sin(DateTime.now().millisecondsSinceEpoch / 400.0);
      });
    });
  }

  Future<Directory> _getAppDirectory() async {
    final directory = await getApplicationDocumentsDirectory();
    final appDir = Directory('${directory.path}/dino_captures');
    if (!await appDir.exists()) {
      await appDir.create(recursive: true);
    }
    return appDir;
  }

  Future<void> _loadCapturedImages() async {
    try {
      final appDir = await _getAppDirectory();
      final files = await appDir.list().toList();
      final imageFiles = files.whereType<File>().where((file) {
        return file.path.toLowerCase().endsWith('.png');
      }).toList();
      
      setState(() {
        _capturedImages = imageFiles;
      });
    } catch (e) {
      print('Erreur chargement images: $e');
    }
  }

  Future<void> _captureImage() async {
    try {
      final RenderRepaintBoundary boundary = _cameraKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final ui.Image image = await boundary.toImage();
      final ByteData? byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final Uint8List pngBytes = byteData!.buffer.asUint8List();

      final appDir = await _getAppDirectory();
      final file = File('${appDir.path}/dino_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(pngBytes);

      setState(() {
        _capturedImages.insert(0, file);
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('📸 Photo sauvegardée !'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _toggleGallery() {
    setState(() {
      _showGallery = !_showGallery;
    });
  }

  void _deleteImage(int index) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer la photo'),
        content: const Text('Voulez-vous vraiment supprimer cette photo ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () {
              _capturedImages[index].delete();
              setState(() {
                _capturedImages.removeAt(index);
              });
              Navigator.pop(context);
            },
            child: const Text('Supprimer', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Widget _buildLargeDinosaur() {
    return Positioned(
      bottom: 50,
      left: MediaQuery.of(context).size.width / 2 - 120,
      child: Transform.rotate(
        angle: _dinoRotation,
        child: Transform.scale(
          scale: _dinoScale,
          child: Container(
            width: 240,
            height: 240,
            decoration: const BoxDecoration(
              color: Colors.transparent,
            ),
            child: Stack(
              children: [
                // Corps principal du dinosaure
                Positioned(
                  top: 60,
                  left: 60,
                  child: Container(
                    width: 120,
                    height: 100,
                    decoration: BoxDecoration(
                      color: Colors.green[700],
                      borderRadius: BorderRadius.circular(60),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.green[500]!,
                          Colors.green[800]!,
                        ],
                      ),
                    ),
                  ),
                ),
                
                // Tête
                Positioned(
                  top: 40,
                  left: 150,
                  child: Container(
                    width: 60,
                    height: 50,
                    decoration: BoxDecoration(
                      color: Colors.green[800],
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(30),
                        topRight: Radius.circular(30),
                        bottomLeft: Radius.circular(15),
                        bottomRight: Radius.circular(30),
                      ),
                    ),
                  ),
                ),
                
                // Œil
                Positioned(
                  top: 50,
                  left: 170,
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                Positioned(
                  top: 52,
                  left: 172,
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: Colors.black,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                
                // Bouche
                Positioned(
                  top: 65,
                  left: 165,
                  child: Container(
                    width: 20,
                    height: 8,
                    decoration: BoxDecoration(
                      color: Colors.red[300],
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                
                // Pattes avant
                Positioned(
                  bottom: 30,
                  left: 75,
                  child: Container(
                    width: 15,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.green[800],
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 30,
                  left: 135,
                  child: Container(
                    width: 15,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.green[800],
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                
                // Pattes arrière
                Positioned(
                  bottom: 20,
                  left: 50,
                  child: Container(
                    width: 20,
                    height: 50,
                    decoration: BoxDecoration(
                      color: Colors.green[800],
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 20,
                  left: 160,
                  child: Container(
                    width: 20,
                    height: 50,
                    decoration: BoxDecoration(
                      color: Colors.green[800],
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                
                // Queue
                Positioned(
                  top: 70,
                  left: 20,
                  child: Transform.rotate(
                    angle: -0.3,
                    child: Container(
                      width: 50,
                      height: 15,
                      decoration: BoxDecoration(
                        color: Colors.green[700],
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                
                // Écailles sur le dos
                ...List.generate(6, (index) {
                  return Positioned(
                    top: 40 + index * 12,
                    left: 70 + index * 4,
                    child: Container(
                      width: 20 - index * 1.5,
                      height: 15,
                      decoration: BoxDecoration(
                        color: Colors.green[900],
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.3),
                            blurRadius: 2,
                            offset: const Offset(1, 1),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                
                // Effet de brillance
                Positioned(
                  top: 65,
                  left: 75,
                  child: Container(
                    width: 30,
                    height: 20,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCameraView() {
    return Stack(
      children: [
        // Vue caméra avec clé pour capture
        RepaintBoundary(
          key: _cameraKey,
          child: Stack(
            children: [
              CameraPreview(_controller),
              
              // Grand dinosaure
              if (_dinoVisible) _buildLargeDinosaur(),
            ],
          ),
        ),
        
        // Bouton de capture
        Positioned(
          bottom: 30,
          left: 0,
          right: 0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              // Bouton galerie
              FloatingActionButton(
                onPressed: _toggleGallery,
                backgroundColor: Colors.blue,
                child: const Icon(Icons.photo_library, color: Colors.white),
              ),
              
              // Bouton capture
              FloatingActionButton(
                onPressed: _captureImage,
                backgroundColor: Colors.red,
                child: const Icon(Icons.camera_alt, color: Colors.white, size: 30),
              ),
              
              // Bouton espace vide pour l'équilibre
              const SizedBox(width: 60),
            ],
          ),
        ),
        
        // Instructions
        Positioned(
          top: 50,
          left: 0,
          right: 0,
          child: Container(
            padding: const EdgeInsets.all(16),
            color: Colors.black54,
            child: Column(
              children: [
                const Text(
                  '🦖 DINO AR CAPTURE 🦖',
                  style: TextStyle(
                    color: Colors.green,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _dinoVisible 
                      ? 'Capturez la photo' 
                      : 'Pointez la caméra vers une image...',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
        
        // Indicateur de chargement du dino
        if (!_dinoVisible)
          Positioned(
            bottom: 150,
            left: 0,
            right: 0,
            child: Column(
              children: [
                const CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.green),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Recherche de dinosaure...',
                  style: TextStyle(color: Colors.white),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildGalleryView() {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Galerie Dino 📸'),
        backgroundColor: Colors.green[700],
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _toggleGallery,
        ),
        actions: [
          if (_capturedImages.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep),
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Tout supprimer'),
                    content: const Text('Supprimer toutes les photos ?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Annuler'),
                      ),
                      TextButton(
                        onPressed: () {
                          for (var file in _capturedImages) {
                            file.delete();
                          }
                          setState(() {
                            _capturedImages.clear();
                          });
                          Navigator.pop(context);
                        },
                        child: const Text('Tout supprimer', style: TextStyle(color: Colors.red)),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
      body: _capturedImages.isEmpty
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.photo_library, size: 80, color: Colors.grey),
                  SizedBox(height: 20),
                  Text(
                    'Aucune photo capturée',
                    style: TextStyle(color: Colors.grey, fontSize: 18),
                  ),
                  SizedBox(height: 10),
                  Text(
                    'Retournez à la caméra pour capturer des photos avec le dinosaure !',
                    style: TextStyle(color: Colors.grey),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.all(8),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
              ),
              itemCount: _capturedImages.length,
              itemBuilder: (context, index) {
                return GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => Scaffold(
                          backgroundColor: Colors.black,
                          appBar: AppBar(
                            backgroundColor: Colors.black,
                            leading: IconButton(
                              icon: const Icon(Icons.arrow_back, color: Colors.white),
                              onPressed: () => Navigator.pop(context),
                            ),
                            actions: [
                              IconButton(
                                icon: const Icon(Icons.delete, color: Colors.red),
                                onPressed: () {
                                  _deleteImage(index);
                                  Navigator.pop(context);
                                },
                              ),
                            ],
                          ),
                          body: PhotoView(
                            imageProvider: FileImage(_capturedImages[index]),
                            backgroundDecoration: const BoxDecoration(color: Colors.black),
                          ),
                        ),
                      ),
                    );
                  },
                  onLongPress: () => _deleteImage(index),
                  child: Stack(
                    children: [
                      Image.file(
                        _capturedImages[index],
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: double.infinity,
                      ),
                      Positioned(
                        top: 5,
                        right: 5,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.zoom_in, color: Colors.white, size: 16),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: _toggleGallery,
        backgroundColor: Colors.green,
        child: const Icon(Icons.camera_alt),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_isCameraReady) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(Colors.green)),
            SizedBox(height: 20),
            Text(
              'Préparation du Dino AR...',
              style: TextStyle(color: Colors.white),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: _showGallery ? _buildGalleryView() : _buildCameraView(),
    );
  }

  @override
  void dispose() {
    _detectionTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }
}
