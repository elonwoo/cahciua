import bigInt from 'big-integer';
import { Api, type TelegramClient } from 'teleproto';
import { StickersetInvalidError } from 'teleproto/errors';

import type { Attachment, TelegramMessage, TelegramMessageEdit } from './types';

/**
 * Pack titles are display metadata. A set Telegram reports as invalid can never
 * become valid on retry, so it degrades to `undefined` instead of wedging the
 * chat; every other failure (network, flood wait, auth) stays retriable.
 */
const stickerSetIfReachable = async (
  client: TelegramClient,
  inputSet: Api.TypeInputStickerSet,
): Promise<Api.messages.StickerSet | undefined> => {
  try {
    const set = await client.getStickerSet(inputSet);
    return set instanceof Api.messages.StickerSet ? set : undefined;
  } catch (error) {
    if (error instanceof StickersetInvalidError) return undefined;
    throw error;
  }
};

const resolveAttachmentTitles = async (client: TelegramClient, attachments: Attachment[] | undefined): Promise<void> => {
  if (!attachments) return;
  await Promise.all(attachments.map(async att => {
    if (!att.stickerSetId || !att.stickerSetAccessHash || att.stickerSetName) return;
    const set = await stickerSetIfReachable(client, new Api.InputStickerSetID({
      id: bigInt(att.stickerSetId),
      accessHash: bigInt(att.stickerSetAccessHash),
    }));
    att.stickerSetName = set?.set.title ?? 'unknown';
  }));
};

export const resolveMessageMetadata = async (client: TelegramClient, msg: TelegramMessage | TelegramMessageEdit): Promise<void> => {
  await resolveAttachmentTitles(client, msg.attachments);
};
