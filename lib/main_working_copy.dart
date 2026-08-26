import 'dart:io';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_commons/google_mlkit_commons.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:path_provider/path_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final cameras = await availableCameras();

  if (cameras.isEmpty) {
    runApp(const ErrorApp(message: 'No camera available'));
    return;
  }

  CameraDescription selectedCamera = cameras.first;

  for (final camera in cameras) {
    if (camera.lensDirection == CameraLensDirection.front) {
      selectedCamera = camera;
      break;
    }
  }

  runApp(FaceDetectionApp(camera: selectedCamera));
}

class ErrorApp extends StatelessWidget {
  final String message;

  const ErrorApp({
    super.key,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: Center(
          child: Text(
            message,
            style: const TextStyle(fontSize: 20),
          ),
        ),
      ),
    );
  }
}

class FaceDetectionApp extends StatelessWidget {
  final CameraDescription camera;

  const FaceDetectionApp({
    super.key,
    required this.camera,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Face Classification',
      theme: ThemeData(
        useMaterial3: true,
      ),
      home: FaceDetectionScreen(camera: camera),
    );
  }
}

class FaceDetectionScreen extends StatefulWidget {
  final CameraDescription camera;

  const FaceDetectionScreen({
    super.key,
    required this.camera,
  });

  @override
  State<FaceDetectionScreen> createState() =>
      _FaceDetectionScreenState();
}

class _FaceDetectionScreenState
    extends State<FaceDetectionScreen> {
  late CameraController _cameraController;
  late FaceDetector _faceDetector;

  Interpreter? _interpreter;

  bool _isCameraInitialized = false;
  bool _isProcessing = false;

  String _status = 'Starting camera...';

  int _faceCount = 0;

  Rect? _faceBoundingBox;

  // This is the actual cropped face that will be shown
  // after preprocessing.
  Uint8List? _croppedFaceBytes;

  double? _classAProbability;
  double? _classBProbability;

  DateTime _lastProcessedTime =
  DateTime.fromMillisecondsSinceEpoch(0);

  static const int processingIntervalMs = 200;

  // Temporary threshold.
  //
  // Example:
  //   ClassA = 0.92 -> ClassA
  //   ClassA = 0.55 -> Not recognized
  //
  // We can tune this later using validation data.
  static const double recognitionThreshold = 0.95;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    _faceDetector = FaceDetector(
      options: FaceDetectorOptions(
        performanceMode: FaceDetectorMode.fast,
        enableLandmarks: false,
        enableContours: false,
        enableClassification: false,
      ),
    );

    try {
      // ------------------------------------------------------------
      // LOAD TFLITE MODEL
      // ------------------------------------------------------------

      _interpreter = await Interpreter.fromAsset(
        'assets/face_classifier.tflite',
      );

      final inputTensor = _interpreter!.getInputTensor(0);
      final outputTensor = _interpreter!.getOutputTensor(0);

      debugPrint('===== TFLITE MODEL INFO =====');
      debugPrint('Input name: ${inputTensor.name}');
      debugPrint('Input shape: ${inputTensor.shape}');
      debugPrint('Input type: ${inputTensor.type}');
      debugPrint('Output name: ${outputTensor.name}');
      debugPrint('Output shape: ${outputTensor.shape}');
      debugPrint('Output type: ${outputTensor.type}');
      debugPrint('=============================');

      // ------------------------------------------------------------
      // CAMERA
      // ------------------------------------------------------------

      _cameraController = CameraController(
        widget.camera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid
            ? ImageFormatGroup.nv21
            : ImageFormatGroup.bgra8888,
      );

      await _cameraController.initialize();

      if (!mounted) {
        return;
      }

      setState(() {
        _isCameraInitialized = true;
        _status = 'No person recognized';
      });

      await _cameraController.startImageStream(
        _processCameraImage,
      );
    } catch (e, stackTrace) {
      debugPrint('Initialization error: $e');
      debugPrint('$stackTrace');

      if (!mounted) {
        return;
      }

      setState(() {
        _status = 'Initialization error';
      });
    }
  }

  // =================================================================
  // CAMERA FRAME PROCESSING
  // =================================================================

  Future<void> _processCameraImage(CameraImage image) async {
    if (_isProcessing) {
      return;
    }

    final now = DateTime.now();

    if (now
        .difference(_lastProcessedTime)
        .inMilliseconds <
        processingIntervalMs) {
      return;
    }

    _lastProcessedTime = now;
    _isProcessing = true;

    try {
      // ------------------------------------------------------------
      // 1. SEND CAMERA FRAME TO ML KIT
      // ------------------------------------------------------------

      final inputImage =
      _inputImageFromCameraImage(image);

      if (inputImage == null) {
        debugPrint(
          'Could not convert CameraImage to InputImage',
        );
        return;
      }

      final faces =
      await _faceDetector.processImage(inputImage);

      if (!mounted) {
        return;
      }

      // ------------------------------------------------------------
      // NO FACE
      // ------------------------------------------------------------

      if (faces.isEmpty) {
        setState(() {
          _faceCount = 0;
          _faceBoundingBox = null;
          _croppedFaceBytes = null;
          _classAProbability = null;
          _classBProbability = null;
          _status = 'No person recognized';
        });

        debugPrint('No face detected');
        return;
      }

      // ------------------------------------------------------------
      // MULTIPLE FACES
      // ------------------------------------------------------------

      if (faces.length > 1) {
        setState(() {
          _faceCount = faces.length;
          _faceBoundingBox = faces.first.boundingBox;
          _croppedFaceBytes = null;
          _classAProbability = null;
          _classBProbability = null;
          _status = '${faces.length} FACES DETECTED';
        });

        debugPrint(
          'Multiple faces detected: ${faces.length}',
        );

        return;
      }

      // ------------------------------------------------------------
      // ONE FACE
      // ------------------------------------------------------------

      final face = faces.first;

      setState(() {
        _faceCount = 1;
        _faceBoundingBox = face.boundingBox;
      });

      debugPrint(
        'Face bounding box: ${face.boundingBox}',
      );

      // ------------------------------------------------------------
      // 2-4. CONVERT + ROTATE + CROP + RESIZE
      // ------------------------------------------------------------

      final processedFace =
      _prepareFaceForModel(
        image,
        face.boundingBox,
      );

      if (processedFace == null) {
        debugPrint(
          'Could not prepare face image for TFLite',
        );
        return;
      }

      // ------------------------------------------------------------
      // PREVIEW THE ACTUAL IMAGE FED TO THE MODEL
      // ------------------------------------------------------------

      final previewBytes =
      Uint8List.fromList(
        img.encodeJpg(
          processedFace,
          quality: 85,
        ),
      );

      // ============================================================
      // SAVE DETECTED FACE IMAGE BEFORE TFLITE CONVERSION
      // ============================================================
      final directory = await getApplicationDocumentsDirectory();
      final String filePath = '/storage/emulated/0/Download/detected_face_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final File savedFile = File(filePath);
      await savedFile.writeAsBytes(previewBytes);

      debugPrint('Saved detected face image to: $filePath');

      // ------------------------------------------------------------
      // 5. TFLITE INFERENCE
      // ------------------------------------------------------------

      final probabilities =
      _runInference(processedFace);

      if (probabilities == null) {
        return;
      }

      final classA = probabilities[0];
      final classB = probabilities[1];

      debugPrint(
        'ClassA probability: '
            '${classA.toStringAsFixed(4)}',
      );

      debugPrint(
        'ClassB probability: '
            '${classB.toStringAsFixed(4)}',
      );

      // ------------------------------------------------------------
      // 6-7. CLASSIFICATION + TEMPORARY THRESHOLD
      // ------------------------------------------------------------

      final maxProbability =
      classA > classB ? classA : classB;

      String newStatus;

      if (maxProbability < recognitionThreshold) {
        newStatus = 'Not recognized';
      } else if (classA > classB) {
        newStatus = 'ClassA';
      } else {
        newStatus = 'ClassB';
      }

      // ------------------------------------------------------------
      // UPDATE UI
      // ------------------------------------------------------------

      if (!mounted) {
        return;
      }

      setState(() {
        _faceCount = 1;
        _faceBoundingBox = face.boundingBox;

        _croppedFaceBytes = previewBytes;

        _classAProbability = classA;
        _classBProbability = classB;

        _status = newStatus;
      });
    } catch (e, stackTrace) {
      debugPrint('Face processing error: $e');
      debugPrint('$stackTrace');
    } finally {
      _isProcessing = false;
    }
  }

  // =================================================================
  // CONVERT CAMERA IMAGE TO ML KIT INPUT IMAGE
  // =================================================================

  InputImage? _inputImageFromCameraImage(
      CameraImage image,
      ) {
    final camera = widget.camera;

    final sensorOrientation =
        camera.sensorOrientation;

    InputImageRotation? rotation;

    if (Platform.isAndroid) {
      var rotationCompensation =
          sensorOrientation;

      if (camera.lensDirection ==
          CameraLensDirection.front) {
        rotationCompensation =
            (sensorOrientation +
                _deviceOrientationRotation()) %
                360;
      } else {
        rotationCompensation =
            (sensorOrientation -
                _deviceOrientationRotation() +
                360) %
                360;
      }

      rotation =
          InputImageRotationValue.fromRawValue(
            rotationCompensation,
          );
    } else {
      rotation =
          InputImageRotationValue.fromRawValue(
            sensorOrientation,
          );
    }

    if (rotation == null) {
      return null;
    }

    final format =
    InputImageFormatValue.fromRawValue(
      image.format.raw,
    );

    if (format == null) {
      return null;
    }

    if (Platform.isAndroid &&
        format != InputImageFormat.nv21) {
      debugPrint(
        'Unsupported Android image format: '
            '${image.format.raw}',
      );
      return null;
    }

    if (Platform.isIOS &&
        format != InputImageFormat.bgra8888) {
      return null;
    }

    if (image.planes.isEmpty) {
      return null;
    }

    final plane = image.planes.first;

    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(
          image.width.toDouble(),
          image.height.toDouble(),
        ),
        rotation: rotation,
        format: format,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }

  // =================================================================
  // PREPARE FACE FOR MODEL
  //
  // CameraImage
  //       ↓
  // NV21 → RGB
  //       ↓
  // rotate
  //       ↓
  // ML Kit bounding box
  //       ↓
  // padding
  //       ↓
  // crop
  //       ↓
  // 224 × 224
  // =================================================================

  img.Image? _prepareFaceForModel(
      CameraImage cameraImage,
      Rect boundingBox,
      ) {
    // ------------------------------------------------------------
    // Convert CameraImage to RGB.
    // ------------------------------------------------------------

    img.Image? rgbImage;

    if (Platform.isAndroid) {
      rgbImage = _nv21ToRgb(cameraImage);
    } else {
      rgbImage = _bgra8888ToRgb(cameraImage);
    }

    if (rgbImage == null) {
      return null;
    }

    debugPrint(
      'Raw RGB image: '
          '${rgbImage.width} x ${rgbImage.height}',
    );

    // ------------------------------------------------------------
    // ML Kit's bounding box is expressed after the input image
    // rotation has been applied.
    //
    // Therefore rotate the RGB image in exactly the same way.
    // ------------------------------------------------------------

    final rotation =
    _getInputImageRotation();

    rgbImage =
        _rotateImageForMlKit(
          rgbImage,
          rotation,
        );

    debugPrint(
      'Rotated RGB image: '
          '${rgbImage.width} x ${rgbImage.height}',
    );

    // ------------------------------------------------------------
    // Clamp bounding box to image.
    // ------------------------------------------------------------

    final imageWidth =
    rgbImage.width.toDouble();

    final imageHeight =
    rgbImage.height.toDouble();

    double left = boundingBox.left;
    double top = boundingBox.top;
    double right = boundingBox.right;
    double bottom = boundingBox.bottom;

    left = left.clamp(0.0, imageWidth);
    top = top.clamp(0.0, imageHeight);
    right = right.clamp(0.0, imageWidth);
    bottom = bottom.clamp(0.0, imageHeight);

    double width = right - left;
    double height = bottom - top;

    if (width <= 1 || height <= 1) {
      debugPrint('Invalid face bounding box');
      return null;
    }

    // ------------------------------------------------------------
    // 1. ADD PADDING
    //
    // 30% of the bounding-box width/height on each side.
    // ------------------------------------------------------------

    const double paddingFactor = 0.30;

    final paddingX =
        width * paddingFactor;

    final paddingY =
        height * paddingFactor;

    left =
        (left - paddingX).clamp(
          0.0,
          imageWidth,
        );

    top =
        (top - paddingY).clamp(
          0.0,
          imageHeight,
        );

    right =
        (right + paddingX).clamp(
          0.0,
          imageWidth,
        );

    bottom =
        (bottom + paddingY).clamp(
          0.0,
          imageHeight,
        );

    width = right - left;
    height = bottom - top;

    if (width <= 1 || height <= 1) {
      return null;
    }

    debugPrint(
      'Padded crop: '
          'left=${left.toStringAsFixed(1)}, '
          'top=${top.toStringAsFixed(1)}, '
          'width=${width.toStringAsFixed(1)}, '
          'height=${height.toStringAsFixed(1)}',
    );

    // ------------------------------------------------------------
    // CROP
    // ------------------------------------------------------------

    final cropped = img.copyCrop(
      rgbImage,
      x: left.round(),
      y: top.round(),
      width: width.round(),
      height: height.round(),
    );

    debugPrint(
      'Face crop before resize: '
          '${cropped.width} x ${cropped.height}',
    );

    // ------------------------------------------------------------
    // 3. RESIZE TO 224 × 224
    // ------------------------------------------------------------

    final resized = img.copyResize(
      cropped,
      width: 224,
      height: 224,
      interpolation: img.Interpolation.linear,
    );

    debugPrint(
      'Face model input: '
          '${resized.width} x ${resized.height}',
    );

    return resized;
  }

  // =================================================================
  // NV21 → RGB
  // =================================================================

  img.Image? _nv21ToRgb(CameraImage image) {
    if (image.planes.isEmpty) {
      return null;
    }

    final bytes = image.planes.first.bytes;

    final width = image.width;
    final height = image.height;

    if (bytes.length <
        width * height * 3 ~/ 2) {
      debugPrint(
        'NV21 buffer is smaller than expected: '
            '${bytes.length}',
      );
      return null;
    }

    final output =
    img.Image(
      width: width,
      height: height,
    );

    final frameSize = width * height;

    for (int y = 0; y < height; y++) {
      final uvRow =
          frameSize + (y >> 1) * width;

      for (int x = 0; x < width; x++) {
        final yIndex =
            y * width + x;

        final uvIndex =
            uvRow + (x & ~1);

        int yValue =
        bytes[yIndex] & 0xff;

        int v =
        bytes[uvIndex] & 0xff;

        int u =
        bytes[uvIndex + 1] & 0xff;

        yValue =
            yValue - 16;

        u = u - 128;
        v = v - 128;

        if (yValue < 0) {
          yValue = 0;
        }

        int r =
        (1.164 * yValue +
            1.596 * v)
            .round();

        int g =
        (1.164 * yValue -
            0.392 * u -
            0.813 * v)
            .round();

        int b =
        (1.164 * yValue +
            2.017 * u)
            .round();

        r = r.clamp(0, 255);
        g = g.clamp(0, 255);
        b = b.clamp(0, 255);

        output.setPixelRgb(
          x,
          y,
          r,
          g,
          b,
        );
      }
    }

    return output;
  }

  // =================================================================
  // BGRA8888 → RGB
  // =================================================================

  img.Image? _bgra8888ToRgb(
      CameraImage image,
      ) {
    if (image.planes.isEmpty) {
      return null;
    }

    final plane = image.planes.first;

    final bytes = plane.bytes;

    final output =
    img.Image(
      width: image.width,
      height: image.height,
    );

    final bytesPerPixel = 4;

    for (int y = 0; y < image.height; y++) {
      for (int x = 0; x < image.width; x++) {
        final index =
            y * plane.bytesPerRow +
                x * bytesPerPixel;

        if (index + 3 >= bytes.length) {
          continue;
        }

        final b =
        bytes[index] & 0xff;

        final g =
        bytes[index + 1] & 0xff;

        final r =
        bytes[index + 2] & 0xff;

        output.setPixelRgb(
          x,
          y,
          r,
          g,
          b,
        );
      }
    }

    return output;
  }

  // =================================================================
  // ROTATE RGB IMAGE THE SAME WAY ML KIT ROTATES IT
  // =================================================================

  img.Image _rotateImageForMlKit(
      img.Image image,
      InputImageRotation rotation,
      ) {
    switch (rotation) {
      case InputImageRotation.rotation0deg:
        return image;

      case InputImageRotation.rotation90deg:
        return img.copyRotate(
          image,
          angle: 90,
        );

      case InputImageRotation.rotation180deg:
        return img.copyRotate(
          image,
          angle: 180,
        );

      case InputImageRotation.rotation270deg:
        return img.copyRotate(
          image,
          angle: 270,
        );
    }
  }

  // =================================================================
  // GET ML KIT ROTATION
  // =================================================================

  InputImageRotation _getInputImageRotation() {
    final camera = widget.camera;

    final sensorOrientation =
        camera.sensorOrientation;

    int rotationCompensation;

    if (Platform.isAndroid) {
      if (camera.lensDirection ==
          CameraLensDirection.front) {
        rotationCompensation =
            (sensorOrientation +
                _deviceOrientationRotation()) %
                360;
      } else {
        rotationCompensation =
            (sensorOrientation -
                _deviceOrientationRotation() +
                360) %
                360;
      }
    } else {
      rotationCompensation =
          sensorOrientation;
    }

    return InputImageRotationValue
        .fromRawValue(
      rotationCompensation,
    ) ??
        InputImageRotation.rotation0deg;
  }

  int _deviceOrientationRotation() {
    final orientation =
        _cameraController.value.deviceOrientation;

    if (orientation ==
        DeviceOrientation.portraitUp) {
      return 0;
    } else if (orientation ==
        DeviceOrientation.landscapeLeft) {
      return 90;
    } else if (orientation ==
        DeviceOrientation.portraitDown) {
      return 180;
    } else if (orientation ==
        DeviceOrientation.landscapeRight) {
      return 270;
    }

    return 0;
  }

  // =================================================================
  // TFLITE INFERENCE
  // =================================================================

  List<double>? _runInference(
      img.Image image,
      ) {
    if (_interpreter == null) {
      return null;
    }

    // Model expects:
    //
    // [1, 224, 224, 3]
    //
    // float32
    //
    // RGB
    //
    // [-1, 1]

    final input =
    List.generate(
      1,
          (_) => List.generate(
        224,
            (y) => List.generate(
          224,
              (x) {
            final pixel =
            image.getPixel(x, y);

            final r =
            pixel.r.toDouble();

            final g =
            pixel.g.toDouble();

            final b =
            pixel.b.toDouble();

            return <double>[
              r,
              g,
              b,
            ];
          },
        ),
      ),
    );

    // Output shape is [1, 2].
    final output =
    List.generate(
      1,
          (_) => List.filled(
        2,
        0.0,
      ),
    );

    _interpreter!.run(
      input,
      output,
    );

    final classA =
    output[0][0];

    final classB =
    output[0][1];

    return [
      classA,
      classB,
    ];
  }

  // =================================================================
  // UI
  // =================================================================

  @override
  Widget build(BuildContext context) {
    if (!_isCameraInitialized) {
      return Scaffold(
        appBar: AppBar(
          title: const Text(
            'Face Classification',
          ),
        ),
        body: Center(
          child: Column(
            mainAxisAlignment:
            MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 20),
              Text(_status),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Face Classification',
        ),
      ),
      body: Column(
        children: [
          // =========================================================
          // CAMERA PREVIEW
          // =========================================================

          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio:
                _cameraController
                    .value
                    .aspectRatio,
                child: CameraPreview(
                  _cameraController,
                ),
              ),
            ),
          ),

          // =========================================================
          // INFORMATION PANEL
          // =========================================================

          Container(
            width: double.infinity,
            padding:
            const EdgeInsets.all(16),
            child: Column(
              children: [
                Text(
                  _status,
                  textAlign:
                  TextAlign.center,
                  style:
                  const TextStyle(
                    fontSize: 24,
                    fontWeight:
                    FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 8),

                Text(
                  'Faces detected: $_faceCount',
                  style:
                  const TextStyle(
                    fontSize: 16,
                  ),
                ),

                const SizedBox(height: 12),

                if (_classAProbability !=
                    null &&
                    _classBProbability !=
                        null) ...[
                  Text(
                    'ClassA: '
                        '${(_classAProbability! * 100).toStringAsFixed(1)}%',
                    style:
                    const TextStyle(
                      fontSize: 17,
                    ),
                  ),

                  const SizedBox(height: 4),

                  Text(
                    'ClassB: '
                        '${(_classBProbability! * 100).toStringAsFixed(1)}%',
                    style:
                    const TextStyle(
                      fontSize: 17,
                    ),
                  ),
                ],

                const SizedBox(height: 12),

                // =================================================
                // ACTUAL CROPPED FACE PREVIEW
                // =================================================

                if (_croppedFaceBytes !=
                    null) ...[
                  const Text(
                    'Actual model input',
                    style:
                    TextStyle(
                      fontSize: 14,
                      fontWeight:
                      FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 6),

                  Container(
                    width: 120,
                    height: 120,
                    decoration:
                    BoxDecoration(
                      border:
                      Border.all(
                        width: 2,
                      ),
                    ),
                    child: Image.memory(
                      _croppedFaceBytes!,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                    ),
                  ),

                  const SizedBox(height: 6),

                  const Text(
                    '224 × 224 RGB crop',
                    style:
                    TextStyle(
                      fontSize: 12,
                      color:
                      Colors.grey,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =================================================================
  // CLEANUP
  // =================================================================

  @override
  void dispose() {
    _cameraController
        .stopImageStream()
        .catchError((_) {});

    _cameraController.dispose();

    _faceDetector.close();

    _interpreter?.close();

    super.dispose();
  }
}