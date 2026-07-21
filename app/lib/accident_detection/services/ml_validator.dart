import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:tflite_flutter/tflite_flutter.dart';

class MlValidator {
  static const int windowSize = 50;
  static const int numFeatures = 8;

  Interpreter? _interpreter;
  List<double> _mean = [];
  List<double> _std = [];

  final List<List<double>> _buffer = [];
  bool _initialized = false;

  bool get isReady => _initialized && _buffer.length >= windowSize;
  bool get isInitialized => _initialized;

  Future<void> init() async {
    try {
      final modelData = await rootBundle.load('assets/accident_model.tflite');
      _interpreter = Interpreter.fromBuffer(modelData.buffer.asUint8List());

      final jsonStr = await rootBundle.loadString('assets/scaler_params.json');
      final params = json.decode(jsonStr) as Map<String, dynamic>;
      _mean = List<double>.from(params['mean']);
      _std = List<double>.from(params['std']);

      if (_mean.length != numFeatures || _std.length != numFeatures) {
        throw Exception('Scaler params must have $numFeatures values');
      }

      _initialized = true;
      print('[MlValidator] Initialized (model loaded, ${modelData.lengthInBytes} bytes)');
    } catch (e) {
      print('[MlValidator] Init failed: $e');
      _initialized = false;
    }
  }

  void addReading(
    double accX,
    double accY,
    double accZ,
    double gyroX,
    double gyroY,
    double gyroZ,
    double speedKmh,
  ) {
    if (!_initialized) return;

    final motionIntensity = sqrt(accX * accX + accY * accY + accZ * accZ);

    final raw = [accX, accY, accZ, gyroX, gyroY, gyroZ, speedKmh, motionIntensity];
    final normalized = List<double>.generate(numFeatures, (i) {
      final s = _std[i];
      if (s == 0) return 0.0;
      return (raw[i] - _mean[i]) / s;
    });

    _buffer.add(normalized);
    if (_buffer.length > windowSize) {
      _buffer.removeAt(0);
    }
  }

  Future<double> predict() async {
    if (!isReady || _interpreter == null) return 0.0;

    final input = Float32List(1 * windowSize * numFeatures);
    for (int t = 0; t < windowSize; t++) {
      for (int f = 0; f < numFeatures; f++) {
        input[t * numFeatures + f] = _buffer[t][f];
      }
    }

    final inputTensor = input.reshape([1, windowSize, numFeatures]);
    final output = List.filled(1, List.filled(1, 0.0));

    _interpreter!.run(inputTensor, output);

    final score = output[0][0];
    print('[MlValidator] Prediction: ${score.toStringAsFixed(4)}');
    return score;
  }

  void reset() {
    _buffer.clear();
  }

  void dispose() {
    _interpreter?.close();
    _buffer.clear();
    _initialized = false;
  }
}
