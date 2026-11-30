import type { Logger } from '@guiiai/logg';

import type { Config } from '../config/config';
import { getChatIds, resolveChatConfig, resolveModel } from '../config/config';
import type { PipelineEvent } from '../pipeline';
import { computeThumbnailHash, createImageToTextResolver } from './image-to-text';
import type { ImageAltTextRecord, ImageToTextResolver } from './image-to-text';

export const createMediaRuntime = (deps: {
  config: Config;
  logger: Logger;
  lookupAltText: (hash: string) => ImageAltTextRecord | null;
  persistAltText: (record: ImageAltTextRecord) => void;
}) => {
  const imageResolvers = new Map<string, ImageToTextResolver>();

  for (const chatId of getChatIds(deps.config)) {
    const config = resolveChatConfig(deps.config, chatId);
    if (!config.imageToText.enabled) continue;
    if (!config.imageToText.model)
      throw new Error(`Chat ${chatId}: imageToText.model is required when enabled`);
    imageResolvers.set(chatId, createImageToTextResolver({
      model: resolveModel(deps.config, config.imageToText.model),
      maxConcurrency: config.imageToText.maxConcurrency,
      logger: deps.logger,
      lookupByHash: deps.lookupAltText,
      persist: deps.persistAltText,
    }));
  }

  // Cache-only hydration for replay and live publication; uncached images are
  // resolved by the blocking ingress path.
  const hydrateAltText = (event: PipelineEvent): void => {
    if (event.type !== 'message' && event.type !== 'edit') return;
    if (!imageResolvers.has(event.chatId)) return;
    for (const attachment of event.attachments) {
      if (attachment.altText || !attachment.thumbnailWebp) continue;
      const cached = deps.lookupAltText(computeThumbnailHash(attachment.thumbnailWebp));
      if (cached) attachment.altText = cached.altText;
    }
  };

  return {
    imageResolvers,
    hydrateAltText,
  };
};

export type MediaRuntime = ReturnType<typeof createMediaRuntime>;
