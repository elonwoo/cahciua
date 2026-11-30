import type { ContentNode } from './types';

export const contentToPlainText = (nodes: ContentNode[]): string =>
  nodes.map(node => {
    if (node.type === 'contact') return [node.displayName, node.phoneNumber, node.vcard].filter(Boolean).join(' ');
    return 'children' in node ? contentToPlainText(node.children) : node.text;
  }).join('');
