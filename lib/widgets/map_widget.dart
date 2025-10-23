import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:xml/xml.dart';
import 'package:flutter_svg/flutter_svg.dart';

class MapWidget extends StatefulWidget {
  final void Function(String stateId) onStateTap;
  final String? highlightedState;
  final bool? isCorrect;

  const MapWidget({
    super.key,
    required this.onStateTap,
    this.highlightedState,
    this.isCorrect,
  });

  @override
  State<MapWidget> createState() => _MapWidgetState();
}

class _MapWidgetState extends State<MapWidget> {
  String? _svg;
  String? _originalSvg;
  double _svgWidth = 611.86;
  double _svgHeight = 695.70;
  Map<String, String> _stateNames = {};

  @override
  void initState() {
    super.initState();
    _loadSvg();
  }

  @override
  void didUpdateWidget(MapWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Update SVG when highlighted state changes
    if (oldWidget.highlightedState != widget.highlightedState ||
        oldWidget.isCorrect != widget.isCorrect) {
      _updateSvgHighlight();
    }
  }

  Future<void> _loadSvg() async {
    try {
      String svgString = await rootBundle.loadString('assets/india.svg');

      // Clean SVG string before parsing
      svgString = _cleanSvgString(svgString);

      _originalSvg = svgString;

      // Parse to extract state names and dimensions
      final doc = XmlDocument.parse(svgString);
      final svgEl = doc.findElements('svg').first;

      // Get dimensions
      final widthAttr = svgEl.getAttribute('width');
      final heightAttr = svgEl.getAttribute('height');
      if (widthAttr != null) {
        _svgWidth = double.tryParse(widthAttr.replaceAll(RegExp(r'[^0-9.]'), '')) ?? _svgWidth;
      }
      if (heightAttr != null) {
        _svgHeight = double.tryParse(heightAttr.replaceAll(RegExp(r'[^0-9.]'), '')) ?? _svgHeight;
      }

      // Extract state IDs and names
      final paths = doc.findAllElements('path');
      for (var path in paths) {
        final id = path.getAttribute('id');
        final title = path.getAttribute('title');
        if (id != null && title != null) {
          _stateNames[id] = title;
        }
      }

      debugPrint('Loaded ${_stateNames.length} states from SVG');

      // Only update if we successfully loaded states
      if (_stateNames.isNotEmpty) {
        _updateSvgHighlight();
      }
    } catch (e, stackTrace) {
      debugPrint('Error loading SVG: $e');
      debugPrint('Stack trace: $stackTrace');
      if (mounted) {
        setState(() {
          _svg = null;
        });
      }
    }
  }

  String _cleanSvgString(String svgString) {
    // Remove metadata tags
    svgString = svgString.replaceAll(
      RegExp(r'<metadata[^>]*>.*?</metadata>', dotAll: true),
      '',
    );

    // Remove empty defs tags
    svgString = svgString.replaceAll(
      RegExp(r'<defs[^>]*>\s*</defs>', dotAll: true),
      '',
    );

    // Remove problematic namespace declarations
    svgString = svgString.replaceAll('xmlns:mapsvg="http://mapsvg.com"', '');
    svgString = svgString.replaceAll('xmlns:dc="http://purl.org/dc/elements/1.1/"', '');
    svgString = svgString.replaceAll('xmlns:cc="http://creativecommons.org/ns#"', '');
    svgString = svgString.replaceAll('xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"', '');
    svgString = svgString.replaceAll('xmlns:svg="http://www.w3.org/2000/svg"', '');

    // Remove mapsvg:geoViewBox attribute
    svgString = svgString.replaceAll(RegExp(r'mapsvg:geoViewBox="[^"]*"'), '');

    // Ensure viewBox exists
    if (!svgString.contains('viewBox=')) {
      svgString = svgString.replaceFirstMapped(
        RegExp(r'width="([^"]*)" height="([^"]*)"'),
            (match) {
          final w = match.group(1);
          final h = match.group(2);
          return 'width="$w" height="$h" viewBox="0 0 $w $h"';
        },
      );
    }

    return svgString;
  }

  void _updateSvgHighlight() {
    if (_originalSvg == null || !mounted) return;

    try {
      // Parse SVG
      final doc = XmlDocument.parse(_originalSvg!);
      final paths = doc.findAllElements('path').toList();

      for (var path in paths) {
        final id = path.getAttribute('id');

        if (id != null && id.startsWith('IN-')) {
          // Set colors based on state
          String fillColor = '#E8F4F8'; // Light blue default
          String strokeColor = '#2C3E50'; // Dark blue-gray stroke
          String strokeWidth = '0.5';

          // Highlight the current state being asked about
          if (widget.highlightedState != null && id == widget.highlightedState) {
            if (widget.isCorrect == true) {
              fillColor = '#4CAF50'; // Green for correct
              strokeColor = '#2E7D32'; // Dark green stroke
              strokeWidth = '2.5';
            } else if (widget.isCorrect == false) {
              fillColor = '#F44336'; // Red for wrong
              strokeColor = '#C62828'; // Dark red stroke
              strokeWidth = '2.5';
            }
          }

          // Update or add attributes safely
          try {
            path.setAttribute('fill', fillColor);
            path.setAttribute('stroke', strokeColor);
            path.setAttribute('stroke-width', strokeWidth);
            path.setAttribute('stroke-linejoin', 'round');
          } catch (e) {
            debugPrint('Error setting attributes for $id: $e');
          }
        }
      }

      final svgString = doc.toXmlString();

      if (mounted) {
        setState(() {
          _svg = svgString;
        });
      }
    } catch (e, stackTrace) {
      debugPrint('Error updating SVG highlight: $e');
      debugPrint('Stack trace: $stackTrace');
    }
  }

  void _onTapDown(TapDownDetails details, Size size) {
    if (_svg == null) return;

    final local = details.localPosition;

    // Calculate the actual SVG position within the FittedBox
    final scaleX = size.width / _svgWidth;
    final scaleY = size.height / _svgHeight;
    final scale = scaleX < scaleY ? scaleX : scaleY;

    final scaledWidth = _svgWidth * scale;
    final scaledHeight = _svgHeight * scale;

    final offsetX = (size.width - scaledWidth) / 2;
    final offsetY = (size.height - scaledHeight) / 2;

    // Convert tap position to SVG coordinates
    final svgX = (local.dx - offsetX) / scale;
    final svgY = (local.dy - offsetY) / scale;

    // Check if tap is within bounds
    if (svgX < 0 || svgX > _svgWidth || svgY < 0 || svgY > _svgHeight) {
      return;
    }

    // Detect state from position
    String? stateId = _detectStateFromPosition(svgX, svgY);

    if (stateId != null) {
      widget.onStateTap(stateId);
    }
  }

  String? _detectStateFromPosition(double x, double y) {
    // Normalized coordinates (0-1 range)
    final nx = x / _svgWidth;
    final ny = y / _svgHeight;

    // Top region - J&K, Himachal, Punjab, Haryana, Uttarakhand
    if (ny < 0.25) {
      if (nx < 0.25) return 'IN-JK'; // Jammu and Kashmir (top-left)
      if (nx < 0.30) return 'IN-HP'; // Himachal Pradesh
      if (nx < 0.35) return 'IN-PB'; // Punjab
      if (nx < 0.38) return 'IN-CH'; // Chandigarh (small)
      if (nx < 0.42) return 'IN-HR'; // Haryana
      if (nx < 0.48) return 'IN-UT'; // Uttarakhand
    }

    // Upper-middle region
    else if (ny < 0.40) {
      if (nx < 0.18) return 'IN-RJ'; // Rajasthan (left)
      if (nx < 0.28) return 'IN-HR'; // Haryana extends down
      if (nx < 0.50) return 'IN-UP'; // Uttar Pradesh (large central)
      if (nx < 0.65) return 'IN-BR'; // Bihar
      if (nx < 0.75) return 'IN-WB'; // West Bengal
      if (nx < 0.82) return 'IN-AS'; // Assam
      if (nx < 0.88) return 'IN-ML'; // Meghalaya
      return 'IN-NL'; // Nagaland (far right)
    }

    // Middle region
    else if (ny < 0.58) {
      if (nx < 0.18) return 'IN-GJ'; // Gujarat
      if (nx < 0.42) return 'IN-MP'; // Madhya Pradesh (large)
      if (nx < 0.54) return 'IN-CT'; // Chhattisgarh
      if (nx < 0.64) return 'IN-JH'; // Jharkhand
      if (nx < 0.75) return 'IN-OR'; // Odisha
      if (nx < 0.78) return 'IN-WB'; // West Bengal extends down
      if (nx < 0.85) return 'IN-MN'; // Manipur
      return 'IN-MZ'; // Mizoram (far right)
    }

    // Lower-middle region
    else if (ny < 0.75) {
      if (nx < 0.28) return 'IN-MH'; // Maharashtra
      if (nx < 0.42) return 'IN-TG'; // Telangana
      if (nx < 0.62) return 'IN-AP'; // Andhra Pradesh
      return 'IN-TR'; // Tripura (far right)
    }

    // Bottom region
    else {
      if (nx < 0.25) return 'IN-KA'; // Karnataka
      if (nx < 0.40) return 'IN-TN'; // Tamil Nadu
      return 'IN-KL'; // Kerala
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_svg == null) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Loading map...'),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        return GestureDetector(
          onTapDown: (d) => _onTapDown(
            d,
            Size(constraints.maxWidth, constraints.maxHeight),
          ),
          child: Container(
            color: Colors.white,
            child: Stack(
              children: [
                // SVG Map with error handling
                Center(
                  child: FittedBox(
                    fit: BoxFit.contain,
                    child: SizedBox(
                      width: _svgWidth,
                      height: _svgHeight,
                      child: Builder(
                        builder: (context) {
                          try {
                            return SvgPicture.string(
                              _svg!,
                              fit: BoxFit.contain,
                              placeholderBuilder: (context) =>
                              const Center(child: CircularProgressIndicator()),
                            );
                          } catch (e) {
                            debugPrint('Error rendering SVG: $e');
                            return Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.map_outlined,
                                    size: 100,
                                    color: Colors.grey,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'Error loading map',
                                    style: TextStyle(color: Colors.grey[600]),
                                  ),
                                ],
                              ),
                            );
                          }
                        },
                      ),
                    ),
                  ),
                ),

                // Feedback overlay
                if (widget.highlightedState != null && widget.isCorrect != null)
                  Positioned(
                    top: 16,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: widget.isCorrect!
                              ? Colors.green.shade700
                              : Colors.red.shade700,
                          borderRadius: BorderRadius.circular(25),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.2),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              widget.isCorrect! ? Icons.check_circle : Icons.cancel,
                              color: Colors.white,
                              size: 24,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              widget.isCorrect! ? 'Correct!' : 'Wrong!',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}