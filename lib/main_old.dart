import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:camera/camera.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image/image.dart' as img;

late List<CameraDescription> _cameras;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _cameras = await availableCameras();
  runApp(const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: FaceAuthenticationApp(),
  ));
}

class FaceAuthenticationApp extends StatefulWidget {
  const FaceAuthenticationApp({super.key});

  @override
  State<FaceAuthenticationApp> createState() => _FaceAuthenticationAppState();
}

class _FaceAuthenticationAppState extends State<FaceAuthenticationApp> {
  CameraController? _cameraController;
  Interpreter? _interpreter;
  List<String> _labels = [];

  bool _isProcessing = false;
  String _predictionResult = "Initializing...";
  double _confidence = 0.0;
  Uint8List? _croppedFaceBytes;
  DateTime _lastFrameTime = DateTime.now();

  @override
  void initState() {
    super.initState();
    _initializeModelAndCamera();
  }

  Future<void> _initializeModelAndCamera() async {
    // 1. Load Labels
    final labelData = await rootBundle.loadString('assets/labels.txt');
    _labels = labelData.split('\n').where((s) => s.isNotEmpty).toList();

    // 2. Load TFLite Model
    _interpreter = await Interpreter.fromAsset('assets/face_classifier_v2.tflite');

    // 3. Select Front Camera
    CameraDescription? frontCamera;
    for (var camera in _cameras) {
      if (camera.lensDirection == CameraLensDirection.front) {
        frontCamera = camera;
        break;
      }
    }
    frontCamera ??= _cameras.first;

    // 4. Initialize Camera Stream
    _cameraController = CameraController(
      frontCamera,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );

    await _cameraController!.initialize();
    print("Camera Initialized Successfully!");
    // 5. Start Stream with 500ms Frame Throttling
    _cameraController!.startImageStream((CameraImage image) {
      print("Streaming camera frame..."); // Check if this prints
      final now = DateTime.now();
      if (!_isProcessing && now.difference(_lastFrameTime).inMilliseconds > 500) {
        _lastFrameTime = now;
        _isProcessing = true;
        _processCameraFrame(image);
      }
    });

    if (mounted) setState(() {});
  }

  void _processCameraFrame(CameraImage cameraImage) async {
    try {
      // Safely extract primitive bytes on the main thread (1ms execution)
      Uint8List rawBytes;
      if (cameraImage.planes.length == 1) {
        rawBytes = cameraImage.planes[0].bytes;
      } else {
        // Fallback for YUV format
        final WriteBuffer allBytes = WriteBuffer();
        for (final Plane plane in cameraImage.planes) {
          allBytes.putUint8List(plane.bytes);
        }
        rawBytes = allBytes.done().buffer.asUint8List();
      }

      // Pass ONLY primitive data types into compute()
      final result = await compute(_preprocessBytesInBackground, {
        'bytes': rawBytes,
        'width': cameraImage.width,
        'height': cameraImage.height,
        'isSinglePlane': cameraImage.planes.length == 1,
      });

      if (result['success'] != true) {
        _isProcessing = false;
        return;
      }

      Float32List inputBuffer = result['inputBuffer'];
      Uint8List previewBytes = result['previewBytes'];

      var input = inputBuffer.reshape([1, 224, 224, 3]);
      var output = List.filled(1 * _labels.length, 0.0).reshape([1, _labels.length]);

      // Run TFLite Inference
      _interpreter!.run(input, output);

      List<double> probabilities = List<double>.from(output[0]);
      debugPrint("Live TFLite Probabilities: $probabilities");

      int maxIndex = 0;
      double maxProb = 0.0;
      for (int i = 0; i < probabilities.length; i++) {
        if (probabilities[i] > maxProb) {
          maxProb = probabilities[i];
          maxIndex = i;
        }
      }

      if (mounted) {
        setState(() {
          _predictionResult = _labels[maxIndex];
          _confidence = maxProb * 100;
          _croppedFaceBytes = previewBytes;
        });
      }
    } catch (e) {
      debugPrint("Inference Exception: $e");
    } finally {
      _isProcessing = false;
    }
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    _interpreter?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text("Face Recognition System"),
        backgroundColor: Colors.blueGrey[900],
      ),
      body: Stack(
        children: [
          // 1. Live Camera Preview
          SizedBox.expand(
            child: CameraPreview(_cameraController!),
          ),

          // 2. Visual Input Preview Thumbnail
          if (_croppedFaceBytes != null)
            Positioned(
              top: 20,
              right: 20,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.greenAccent, width: 3),
                  borderRadius: BorderRadius.circular(8),
                  color: Colors.black54,
                ),
                child: Column(
                  children: [
                    Expanded(
                      child: Image.memory(
                        _croppedFaceBytes!,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Container(
                      color: Colors.black87,
                      width: double.infinity,
                      child: const Text(
                        "Model Input",
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white, fontSize: 10),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // 3. Prediction Result Card
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 24),
              decoration: BoxDecoration(
                color: Colors.black87,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.greenAccent, width: 2),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    "USER: $_predictionResult",
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    "Confidence: ${_confidence.toStringAsFixed(1)}%",
                    style: TextStyle(
                      color: _confidence > 70.0
                          ? Colors.greenAccent
                          : Colors.orangeAccent,
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Top-level function executed on a clean background isolate
Map<String, dynamic> _preprocessBytesInBackground(Map<String, dynamic> params) {
  final Uint8List rawBytes = params['bytes'];
  final int width = params['width'];
  final int height = params['height'];

  img.Image rgbImage;

  try {
    // 1. Check if rawBytes can be decoded as standard image format (JPEG/PNG)
    img.Image? decoded = img.decodeImage(rawBytes);

    if (decoded != null) {
      rgbImage = decoded;
    } else {
      // 2. Direct byte reconstruction for Android Emulator raw stream buffers
      rgbImage = img.Image.fromBytes(
        width: width,
        height: height,
        bytes: rawBytes.buffer,
        order: img.ChannelOrder.bgra, // Standard Android emulator buffer arrangement
      );
    }
  } catch (e) {
    // Fallback: Construct black placeholder image if frame decoding fails
    rgbImage = img.Image(width: width, height: height);
  }

  // 3. Bake frame orientation
  img.Image orientedImage = img.bakeOrientation(rgbImage);

  // 4. Extract central 65% square face crop
  int cropWidth = (orientedImage.width * 0.65).toInt();
  int cropHeight = (orientedImage.height * 0.65).toInt();
  int startX = (orientedImage.width - cropWidth) ~/ 2;
  int startY = (orientedImage.height - cropHeight) ~/ 2;

  img.Image croppedFace = img.copyCrop(
    orientedImage,
    x: startX,
    y: startY,
    width: cropWidth,
    height: cropHeight,
  );

  // 5. Resize to 224x224 for MobileNetV2
  img.Image resizedFace = img.copyResize(croppedFace, width: 224, height: 224);

  // 6. Normalize pixels into continuous Float32 tensor [-1, 1]
  var inputBuffer = Float32List(1 * 224 * 224 * 3);
  int bufferIndex = 0;

  for (int py = 0; py < 224; py++) {
    for (int px = 0; px < 224; px++) {
      var pixel = resizedFace.getPixel(px, py);
      inputBuffer[bufferIndex++] = (pixel.r - 127.5) / 127.5;
      inputBuffer[bufferIndex++] = (pixel.g - 127.5) / 127.5;
      inputBuffer[bufferIndex++] = (pixel.b - 127.5) / 127.5;
    }
  }

  // Generate PNG bytes for preview
  Uint8List previewBytes = Uint8List.fromList(img.encodePng(resizedFace));

  return {
    'success': true,
    'inputBuffer': inputBuffer,
    'previewBytes': previewBytes,
  };
}