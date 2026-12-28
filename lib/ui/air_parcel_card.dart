import 'package:flutter/material.dart';
import '../air/air_session.dart';
import '../sharing/shared_message.dart';
import '../theme/terax_theme.dart';

class AirParcelCard extends StatelessWidget {
  const AirParcelCard({super.key, required this.session});
  final AirSession session;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) {
      final colors = TeraxColors.of(context);
      final visible = session.holding || session.receivingParcel;
      final preview = visible ? session.cardPreview : null;
      return AnimatedSwitcher(
        duration: TeraxMotion.reduced(context)
            ? Duration.zero
            : TeraxMotion.previewExit,
        child: !visible
            ? const SizedBox.shrink()
            : Padding(
                key: ValueKey(session.cardName),
                padding: const EdgeInsets.symmetric(vertical: TeraxSpace.s8),
                child: AnimatedContainer(
                  duration: TeraxMotion.reduced(context)
                      ? Duration.zero
                      : TeraxMotion.interaction,
                  padding: const EdgeInsets.all(TeraxSpace.s12),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(TeraxRadius.lg),
                    border: Border.all(
                      color: colors.mint.withValues(alpha: .55),
                    ),
                    boxShadow: session.cardTitle == 'Listo para soltar'
                        ? [
                            BoxShadow(
                              color: colors.glow,
                              blurRadius: TeraxSpace.s20,
                            ),
                          ]
                        : [],
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: TeraxSize.touch,
                        height: TeraxSize.touch,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(TeraxRadius.sm),
                          child: preview == null
                              ? Icon(
                                  session.holding
                                      ? Icons.back_hand_outlined
                                      : Icons.pan_tool_outlined,
                                  color: colors.mint,
                                )
                              : Image.memory(
                                  preview,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, e, s) => const Icon(
                                    Icons.insert_drive_file_outlined,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(width: TeraxSpace.s8),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              session.cardTitle,
                              style: TeraxText.labelSm.copyWith(
                                color: colors.mint,
                              ),
                            ),
                            Text(
                              SharedMessage.displayName(
                                session.cardName ?? 'Archivo',
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TeraxText.caption,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Cancelar gesto',
                        onPressed: session.cancelParcel,
                        icon: const Icon(Icons.close, size: TeraxSize.iconSm),
                      ),
                    ],
                  ),
                ),
              ),
      );
    },
  );
}
