// widgets/advanced_audio_trimmer.dart
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

class AdvancedAudioTrimmer extends StatefulWidget {
  final File audioFile;
  final Function(double startTime, double endTime) onTrimChanged;
  final double maxDuration;

  const AdvancedAudioTrimmer({
    Key? key,
    required this.audioFile,
    required this.onTrimChanged,
    this.maxDuration = 60.0,
  }) : super(key: key);

  @override
  State<AdvancedAudioTrimmer> createState() => _AdvancedAudioTrimmerState();
}

class _AdvancedAudioTrimmerState extends State<AdvancedAudioTrimmer> with SingleTickerProviderStateMixin {
  final AudioPlayer _audioPlayer = AudioPlayer();
  
  double _audioDuration = 0.0;
  double _startTime = 0.0;
  double _endTime = 0.0;
  double _currentPosition = 0.0;
  double _zoomLevel = 1.0;
  bool _isPlaying = false;
  bool _isLoading = true;
  
  bool _isDraggingStart = false;
  bool _isDraggingEnd = false;
  bool _isHoveringStart = false;
  bool _isHoveringEnd = false;
  
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  
  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);
    
    _pulseAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    
    _initializeAudio();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _initializeAudio() async {
    try {
      setState(() => _isLoading = true);
      
      await _audioPlayer.setFilePath(widget.audioFile.path);
      
      final duration = _audioPlayer.duration;
      if (duration != null) {
        setState(() {
          _audioDuration = duration.inMilliseconds / 1000.0;
          _endTime = min(_audioDuration, widget.maxDuration);
          _isLoading = false;
        });
        
        widget.onTrimChanged(_startTime, _endTime);
      }
      
      _audioPlayer.positionStream.listen((position) {
        if (mounted) {
          setState(() {
            _currentPosition = position.inMilliseconds / 1000.0;
            
            if (_currentPosition >= _endTime) {
              _audioPlayer.pause();
              _audioPlayer.seek(Duration(milliseconds: (_startTime * 1000).toInt()));
              _isPlaying = false;
            }
          });
        }
      });
      
      _audioPlayer.playerStateStream.listen((state) {
        if (mounted) {
          setState(() {
            _isPlaying = state.playing;
          });
        }
      });
      
    } catch (e) {
      print('❌ Error loading audio: $e');
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load audio: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _playTrimmedSection() async {
    try {
      if (_isPlaying) {
        await _audioPlayer.pause();
      } else {
        await _audioPlayer.seek(Duration(milliseconds: (_startTime * 1000).toInt()));
        await _audioPlayer.play();
      }
    } catch (e) {
      print('❌ Error playing audio: $e');
    }
  }

  void _updateStartTime(double newStart) {
    setState(() {
      _startTime = newStart.clamp(0.0, _endTime - 0.5);
      widget.onTrimChanged(_startTime, _endTime);
    });
  }

  void _updateEndTime(double newEnd) {
    setState(() {
      _endTime = newEnd.clamp(_startTime + 0.5, _audioDuration);
      widget.onTrimChanged(_startTime, _endTime);
    });
  }

  String _formatTime(double seconds) {
    final minutes = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toStringAsFixed(1).padLeft(4, '0');
    return '$minutes:$secs';
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Container(
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF1a1a2e),
              const Color(0xFF16213e),
            ],
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ScaleTransition(
              scale: _pulseAnimation,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.music_note,
                  color: Colors.blue,
                  size: 40,
                ),
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Loading audio...',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: 200,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  backgroundColor: Colors.white.withOpacity(0.1),
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.blue),
                  minHeight: 4,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF1a1a2e),
            const Color(0xFF16213e),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.blue.withOpacity(0.3),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.blue, Colors.blue.shade700],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.blue.withOpacity(0.4),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(Icons.music_note, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Audio Trimmer',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Trim and preview your audio',
                      style: TextStyle(
                        color: Colors.white60,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              // Zoom controls
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.1),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildZoomButton(Icons.remove, _zoomLevel > 0.5, () {
                      setState(() => _zoomLevel = max(0.5, _zoomLevel - 0.25));
                    }),
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.blue.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${(_zoomLevel * 100).toInt()}%',
                        style: const TextStyle(
                          color: Colors.blue,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    _buildZoomButton(Icons.add, _zoomLevel < 3.0, () {
                      setState(() => _zoomLevel = min(3.0, _zoomLevel + 0.25));
                    }),
                  ],
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 24),
          
          // Time displays
          Row(
            children: [
              Expanded(child: _buildTimeCard('Start', _startTime, Colors.green)),
              const SizedBox(width: 12),
              Expanded(child: _buildTimeCard('Duration', _endTime - _startTime, Colors.blue)),
              const SizedBox(width: 12),
              Expanded(child: _buildTimeCard('End', _endTime, Colors.red)),
            ],
          ),
          
          const SizedBox(height: 24),
          
          // Waveform with handles
          Container(
            height: 140,
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.3),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.white.withOpacity(0.1),
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: max(300.0, 300 * _zoomLevel),
                  child: _buildWaveformWithHandles(),
                ),
              ),
            ),
          ),
          
          const SizedBox(height: 24),
          
          // Fine-tune sliders
          _buildFineTuneSlider(
            'Start Time',
            _startTime,
            0,
            _endTime - 0.5,
            Colors.green,
            _updateStartTime,
          ),
          
          const SizedBox(height: 16),
          
          _buildFineTuneSlider(
            'End Time',
            _endTime,
            _startTime + 0.5,
            _audioDuration,
            Colors.red,
            _updateEndTime,
          ),
          
          const SizedBox(height: 24),
          
          // Play button
          Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _playTrimmedSection,
                  borderRadius: BorderRadius.circular(30),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: _isPlaying 
                          ? [Colors.orange, Colors.deepOrange]
                          : [Colors.blue, Colors.blue.shade700],
                      ),
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: [
                        BoxShadow(
                          color: (_isPlaying ? Colors.orange : Colors.blue).withOpacity(0.4),
                          blurRadius: 16,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          _isPlaying ? 'Pause Preview' : 'Preview Selection',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          
          const SizedBox(height: 20),
          
          // Quick presets
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              _buildPresetButton('First 15s', 0, 15, Icons.looks_one),
              _buildPresetButton('First 30s', 0, 30, Icons.looks_two),
              _buildPresetButton('First 60s', 0, 60, Icons.looks_3),
              _buildPresetButton('Full Audio', 0, _audioDuration, Icons.select_all),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildZoomButton(IconData icon, bool enabled, VoidCallback onPressed) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onPressed : null,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.all(6),
          child: Icon(
            icon,
            color: enabled ? Colors.white70 : Colors.white24,
            size: 18,
          ),
        ),
      ),
    );
  }

  Widget _buildTimeCard(String label, double time, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: color.withOpacity(0.3),
          width: 1.5,
        ),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              color: color.withOpacity(0.8),
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _formatTime(time),
            style: TextStyle(
              color: color,
              fontSize: 18,
              fontWeight: FontWeight.bold,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFineTuneSlider(
    String label,
    double value,
    double min,
    double max,
    Color color,
    Function(double) onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: color.withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _formatTime(value),
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => onChanged(value - 0.1),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white.withOpacity(0.1)),
                  ),
                  child: const Icon(Icons.remove, color: Colors.white70, size: 18),
                ),
              ),
            ),
            Expanded(
              child: SliderTheme(
                data: SliderThemeData(
                  activeTrackColor: color,
                  inactiveTrackColor: color.withOpacity(0.2),
                  thumbColor: Colors.white,
                  overlayColor: color.withOpacity(0.2),
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 10,
                    elevation: 4,
                  ),
                  trackHeight: 4,
                ),
                child: Slider(
                  value: value.clamp(min, max),
                  min: min,
                  max: max,
                  onChanged: onChanged,
                ),
              ),
            ),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => onChanged(value + 0.1),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white.withOpacity(0.1)),
                  ),
                  child: const Icon(Icons.add, color: Colors.white70, size: 18),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildWaveformWithHandles() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = constraints.maxWidth;
        final startPosition = (_startTime / _audioDuration) * totalWidth;
        final endPosition = (_endTime / _audioDuration) * totalWidth;
        final currentPosX = (_currentPosition / _audioDuration) * totalWidth;
        
        return Stack(
          children: [
            // Waveform
            CustomPaint(
              size: Size(totalWidth, 140),
              painter: WaveformPainter(
                audioDuration: _audioDuration,
                startTime: _startTime,
                endTime: _endTime,
              ),
            ),
            
            // Selected region
            Positioned(
              left: startPosition,
              top: 0,
              child: Container(
                width: endPosition - startPosition,
                height: 140,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.blue.withOpacity(0.3),
                      Colors.blue.withOpacity(0.1),
                    ],
                  ),
                  border: Border(
                    left: BorderSide(color: Colors.green, width: 3),
                    right: BorderSide(color: Colors.red, width: 3),
                  ),
                ),
              ),
            ),
            
            // Playhead
            if (_isPlaying && _currentPosition >= _startTime && _currentPosition <= _endTime)
              Positioned(
                left: currentPosX - 1,
                top: 0,
                child: Container(
                  width: 3,
                  height: 140,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.white.withOpacity(0.6),
                        blurRadius: 8,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                ),
              ),
            
            // Start handle
            _buildHandle(
              position: startPosition,
              color: Colors.green,
              icon: Icons.arrow_forward_ios,
              label: 'START',
              isStart: true,
              onDragStart: () => setState(() => _isDraggingStart = true),
              onDragUpdate: (dx) {
                if (_isDraggingStart) {
                  final newTime = ((startPosition + dx) / totalWidth) * _audioDuration;
                  _updateStartTime(newTime);
                }
              },
              onDragEnd: () => setState(() => _isDraggingStart = false),
              onHoverChange: (hovering) => setState(() => _isHoveringStart = hovering),
              isHovering: _isHoveringStart,
              isDragging: _isDraggingStart,
            ),
            
            // End handle
            _buildHandle(
              position: endPosition,
              color: Colors.red,
              icon: Icons.arrow_back_ios,
              label: 'END',
              isStart: false,
              onDragStart: () => setState(() => _isDraggingEnd = true),
              onDragUpdate: (dx) {
                if (_isDraggingEnd) {
                  final newTime = ((endPosition + dx) / totalWidth) * _audioDuration;
                  _updateEndTime(newTime);
                }
              },
              onDragEnd: () => setState(() => _isDraggingEnd = false),
              onHoverChange: (hovering) => setState(() => _isHoveringEnd = hovering),
              isHovering: _isHoveringEnd,
              isDragging: _isDraggingEnd,
            ),
            
            // Time markers
            ...List.generate(
              (_audioDuration / 5).ceil(),
              (index) {
                final time = index * 5.0;
                if (time > _audioDuration) return const SizedBox();
                
                final position = (time / _audioDuration) * totalWidth;
                
                return Positioned(
                  left: position,
                  bottom: 4,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 2,
                        height: 12,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.4),
                          borderRadius: BorderRadius.circular(1),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.6),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '${time.toInt()}s',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }

  Widget _buildHandle({
    required double position,
    required Color color,
    required IconData icon,
    required String label,
    required bool isStart,
    required VoidCallback onDragStart,
    required Function(double) onDragUpdate,
    required VoidCallback onDragEnd,
    required Function(bool) onHoverChange,
    required bool isHovering,
    required bool isDragging,
  }) {
    return Positioned(
      left: position - 18,
      top: 0,
      child: MouseRegion(
        onEnter: (_) => onHoverChange(true),
        onExit: (_) => onHoverChange(false),
        child: GestureDetector(
          onPanStart: (_) => onDragStart(),
          onPanUpdate: (details) => onDragUpdate(details.delta.dx),
          onPanEnd: (_) => onDragEnd(),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 36,
            height: 140,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  color,
                  color.withOpacity(0.8),
                ],
              ),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: Colors.white,
                width: (isHovering || isDragging) ? 3 : 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: color.withOpacity(0.5),
                  blurRadius: (isHovering || isDragging) ? 16 : 8,
                  spreadRadius: (isHovering || isDragging) ? 2 : 0,
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.drag_indicator,
                    color: Colors.white,
                    size: 16,
                  ),
                ),
                const SizedBox(height: 8),
                Icon(icon, color: Colors.white, size: 14),
                const SizedBox(height: 8),
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPresetButton(String label, double start, double end, IconData icon) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          setState(() {
            _startTime = start.clamp(0, _audioDuration - 0.5);
            _endTime = end.clamp(_startTime + 0.5, _audioDuration);
            widget.onTrimChanged(_startTime, _endTime);
          });
        },
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.05),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withOpacity(0.2),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: Colors.white70, size: 16),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class WaveformPainter extends CustomPainter {
  final double audioDuration;
  final double startTime;
  final double endTime;

  WaveformPainter({
    required this.audioDuration,
    required this.startTime,
    required this.endTime,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    
    final barWidth = 4.0;
    final barSpacing = 2.0;
    final totalBars = (size.width / (barWidth + barSpacing)).floor();
    
    for (int i = 0; i < totalBars; i++) {
      final x = i * (barWidth + barSpacing);
      final time = (i / totalBars) * audioDuration;
      
      final normalizedPos = i / totalBars;
      final baseHeight = size.height * 0.4;
      final variance = sin(normalizedPos * 12) * cos(normalizedPos * 30);
      final height = baseHeight * (0.6 + 0.4 * variance);
      
      final y = (size.height - height) / 2;
      
      final isSelected = time >= startTime && time <= endTime;
      
      final gradient = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: isSelected
          ? [Colors.blue.shade400, Colors.blue.shade600]
          : [Colors.white.withOpacity(0.3), Colors.white.withOpacity(0.15)],
      );
      
      final rect = Rect.fromLTWH(x, y, barWidth, height);
      paint.shader = gradient.createShader(rect);
      
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(2)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant WaveformPainter oldDelegate) {
    return oldDelegate.startTime != startTime || 
           oldDelegate.endTime != endTime ||
           oldDelegate.audioDuration != audioDuration;
  }
}