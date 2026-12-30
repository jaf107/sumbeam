import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/svg_path.dart';
import '../look/words.dart';
import '../money/card_picture.dart';
import '../money/changes.dart';
import '../money/money_store.dart';
import '../shared/big_button.dart';
import '../shared/bottom_bar.dart';
import '../shared/page_frame.dart';
import 'card_face.dart';
import 'card_photos.dart';

/// The person moves their card photo into the card's frame and drags the grey band onto the number (CC22). Only the
/// framed part with the band burned in is kept, and only on this device, so the number is never kept.
class MyPhotoPage extends StatefulWidget {
  const MyPhotoPage(this.cardName, {super.key, required this.photo});

  final String cardName;

  /// The whole photo. Dropped when the page closes.
  final Uint8List photo;

  @override
  State<MyPhotoPage> createState() => _MyPhotoPageState();
}

class _MyPhotoPageState extends State<MyPhotoPage> {
  final _moved = TransformationController();

  /// The frame's size on the screen, as last drawn.
  Size _frameSize = Size.zero;

  /// The whole photo, read. Let go when the page closes.
  ui.Image? _image;

  /// The band's top, as a share of the frame's height. It starts on a card's number line.
  double _bandTop = 0.46;
  static const _bandHeight = 0.3; // the number and the date under it

  /// The photo's width to its height, once it is read.
  double? get _shape => _image == null ? null : _image!.width / _image!.height;

  /// Twice the card page's picture, so it is sharp there.
  static const _keptWidth = 304.0;

  @override
  void initState() {
    super.initState();
    _readShape();
  }

  Future<void> _readShape() async {
    final codec = await ui.instantiateImageCodec(widget.photo);
    final image = (await codec.getNextFrame()).image;
    if (!mounted) return image.dispose();
    setState(() => _image = image);
  }

  @override
  void dispose() {
    _image?.dispose();
    _moved.dispose();
    super.dispose();
  }

  /// Draws what the frame shows, the band included, at [_keptWidth]. Nothing outside the frame is kept.
  Future<void> _use() async {
    final (image, frame) = (_image!, _frameSize);
    final scale = _keptWidth / frame.width;
    final kept = Size(_keptWidth, _keptWidth / CardFace.ratio);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Offset.zero & kept)
      ..scale(scale)
      ..save()
      ..transform(_moved.value.storage);
    final photo = _photoSize(frame, _shape!);
    canvas
      ..drawImageRect(
        image,
        Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
        Offset.zero & photo,
        Paint()..filterQuality = FilterQuality.medium,
      )
      ..restore();
    final band = Rect.fromLTWH(0, _bandTop * frame.height, frame.width, _bandHeight * frame.height);
    canvas.drawRect(band, Paint()..color = CoveredBand.colour);
    final icon = band.height * 0.6;
    canvas
      ..translate(band.center.dx - icon / 2, band.center.dy - icon / 2)
      ..scale(icon / 24)
      ..drawPath(
        pathFromSvg(AppIcon.eyeOff.drawing),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0xffffffff)
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round,
      );
    final picture = recorder.endRecording();
    final drawn = await picture.toImage(kept.width.round(), kept.height.round());
    final png = await drawn.toByteData(format: ui.ImageByteFormat.png);
    drawn.dispose();
    if (png == null || !mounted) return;
    final store = MoneyScope.read(context);
    final card = store.now.accountCalled(widget.cardName);
    if (card == null) return;
    CardPhotosScope.of(context).keep(card, png.buffer.asUint8List());
    store.change(store.now.withPicture(card.name, CardPicture(kind: PictureKind.photo, colour: card.picture.colour)));
    Navigator.pop(context);
  }

  /// At its smallest the photo just covers the frame, so no empty edge is ever kept.
  static Size _photoSize(Size frame, double shape) =>
      shape > CardFace.ratio ? Size(frame.height * shape, frame.height) : Size(frame.width, frame.width / shape);

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return PageFrame(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, pageTop(context), 20, MediaQuery.paddingOf(context).bottom + 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            const Words('Front only. Cover the number.', size: WordSize.sheet, heavy: true),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 16,
                children: [
                  // As wide as there is room for, and smaller when the page is low, such as a phone held sideways.
                  Flexible(
                    child: LayoutBuilder(
                      builder: (_, box) {
                        final width = min(box.maxWidth, box.maxHeight * CardFace.ratio);
                        final frame = Size(width, width / CardFace.ratio);
                        return Align(
                          heightFactor: 1,
                          child: SizedBox.fromSize(size: frame, child: _editor(frame)),
                        );
                      },
                    ),
                  ),
                  Paragraph(
                    'Drag and pinch the photo to fill the frame. Drag the band onto the number and date.',
                    color: look.quietInk,
                  ),
                ],
              ),
            ),
            ButtonPair(
              BigButton('Use this photo', onTap: _shape == null ? null : _use),
              BigButton('Cancel', isMain: false, onTap: () => Navigator.pop(context)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _editor(Size frame) {
    final shape = _shape;
    final bandTop = _bandTop * frame.height;
    final bandHeight = _bandHeight * frame.height;
    _frameSize = frame;
    final photo = shape == null
        ? const SizedBox()
        : SizedBox.fromSize(
            size: _photoSize(frame, shape),
            child: Image.memory(widget.photo, fit: BoxFit.fill),
          );
    return ClipRRect(
      borderRadius: BorderRadius.circular(frame.width * 10 / 152),
      child: Stack(
        children: [
          Positioned.fill(
            child: Stack(
              children: [
                Positioned.fill(
                  child: Semantics(
                    label: 'Your photo. Drag and pinch it to fill the frame.',
                    child: InteractiveViewer(
                      transformationController: _moved,
                      constrained: false,
                      minScale: 1,
                      maxScale: 5,
                      child: photo,
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: bandTop,
                  child: CoveredBand(height: bandHeight),
                ),
              ],
            ),
          ),
          // The grip and the band's touch area lie on top. The grip isn't kept. At least 44 high.
          Positioned(
            left: 0,
            right: 0,
            top: bandTop + bandHeight / 2 - 22,
            height: 44,
            child: Semantics(
              label: 'The band over the number. Drag it up or down.',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onVerticalDragUpdate: (drag) => setState(() {
                  _bandTop = (_bandTop + drag.delta.dy / frame.height).clamp(0.0, 1 - _bandHeight);
                }),
                child: const Align(
                  alignment: Alignment(0.92, 0),
                  child: LineIcon(AppIcon.list, size: 18, color: Color(0xffffffff), thickness: 2.4),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
