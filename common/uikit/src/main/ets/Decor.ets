export interface DecorItem {
  key: string;
  name: string;
  line: string;
  cost: number;
  unlockTails: number;
  swatch: string;
}

export const COATS: DecorItem[] = [
  { key: 'snow', name: '雪白', line: '初见时的本源模样', cost: 0, unlockTails: 1, swatch: '#EAE3D7' },
  { key: 'wisteria', name: '紫藤', line: '山海明月下垂落的淡紫花穗', cost: 0, unlockTails: 3, swatch: '#C4B0DF' },
  { key: 'moon', name: '竹青', line: '深林晨露里的嫩竹新芽', cost: 0, unlockTails: 6, swatch: '#B3CEBA' },
  { key: 'autumn', name: '琥珀', line: '九尾时的一身秋光', cost: 0, unlockTails: 9, swatch: '#E5C487' },
  { key: 'apricot', name: '桃夭', line: '春雨后的第一枝', cost: 400, unlockTails: 1, swatch: '#E8B6B4' },
  { key: 'dai', name: '天青', line: '雨过天青，远山微岚', cost: 400, unlockTails: 1, swatch: '#A8C6C8' },
  { key: 'maple', name: '丹枫', line: '秋山里的一点红', cost: 600, unlockTails: 1, swatch: '#DF9B78' },
  { key: 'jade', name: '墨韵', line: '夜读松烟，尾尖晕墨', cost: 900, unlockTails: 1, swatch: '#5B606B' },
];

export const CUSHIONS: DecorItem[] = [
  { key: 'none', name: '不用蒲团', line: '席地而坐', cost: 0, unlockTails: 1, swatch: '#6E645B' },
  { key: 'plain', name: '素蒲团', line: '最初的那一个', cost: 0, unlockTails: 1, swatch: '#E8DDCB' },
  { key: 'reed', name: '青蒲团', line: '新编的菖蒲', cost: 0, unlockTails: 2, swatch: '#CDD5C3' },
  { key: 'cinnabar', name: '朱蒲团', line: '印泥一样的暖色', cost: 0, unlockTails: 5, swatch: '#DDB2A3' },
  { key: 'bamboo', name: '竹席', line: '夏天坐着凉快', cost: 300, unlockTails: 1, swatch: '#E6D7AE' },
  { key: 'lotus', name: '荷叶', line: '坐在一片荷叶上', cost: 500, unlockTails: 1, swatch: '#A7BD92' },
  { key: 'brocade', name: '云锦垫', line: '织着金色云纹', cost: 800, unlockTails: 1, swatch: '#3F4C68' },
];

export const ORNAMENTS: DecorItem[] = [
  { key: 'none', name: '不摆', line: '案头空着，更清静', cost: 0, unlockTails: 1, swatch: '#6E645B' },
  { key: 'censer', name: '香炉', line: '一缕轻烟', cost: 0, unlockTails: 4, swatch: '#6E645B' },
  { key: 'scroll', name: '书卷', line: '读到一半', cost: 0, unlockTails: 7, swatch: '#D9CCB9' },
  { key: 'lamp', name: '青灯', line: '夜里也亮着', cost: 0, unlockTails: 9, swatch: '#C2462B' },
  { key: 'tea', name: '茶盏', line: '青瓷，温着茶', cost: 300, unlockTails: 1, swatch: '#CFE0D6' },
  { key: 'inkstone', name: '砚台', line: '墨已磨好', cost: 500, unlockTails: 1, swatch: '#3A342E' },
  { key: 'plum', name: '梅瓶', line: '插一枝红梅', cost: 700, unlockTails: 1, swatch: '#E4ECEE' },
  { key: 'pine', name: '小松', line: '案头一棵小松', cost: 900, unlockTails: 1, swatch: '#6F8B5E' },
];

export interface CoatColors {
  body: string;
  bodyLine: string;
  faceLine: string;
  chest: string;
  earInner: string;
  tail: string;
  tailLine: string;
  tailRoot: string;
  tailMid: string;
  tailTip: string;
  tailAura: string;
  eye: string;
}

export function coatColors(key: string): CoatColors {
  switch (key) {
    case 'wisteria':
      return {
        body: '#FFFDF8', bodyLine: '#D9CCB9', faceLine: '#E4DACB', chest: '#FFFFFF', earInner: '#EDDFD3',
        tail: '#C4B0DF', tailLine: '#9A7EC0', tailRoot: '#9A7EC0', tailMid: '#C4B0DF', tailTip: '#F4EFFA', tailAura: '185, 150, 230', eye: '#2A2521'
      };
    case 'moon':
      return {
        body: '#FFFDF8', bodyLine: '#D9CCB9', faceLine: '#E4DACB', chest: '#FFFFFF', earInner: '#EDDFD3',
        tail: '#B3CEBA', tailLine: '#7FA68A', tailRoot: '#7FA68A', tailMid: '#B3CEBA', tailTip: '#EFF6F1', tailAura: '154, 196, 166', eye: '#2A2521'
      };
    case 'ash':
      return {
        body: '#FFFDF8', bodyLine: '#D9CCB9', faceLine: '#E4DACB', chest: '#FFFFFF', earInner: '#EDDFD3',
        tail: '#C5CBD0', tailLine: '#9BA3AA', tailRoot: '#9BA3AA', tailMid: '#C5CBD0', tailTip: '#F1F3F5', tailAura: '180, 188, 196', eye: '#2A2521'
      };
    case 'autumn':
      return {
        body: '#FFFDF8', bodyLine: '#D9CCB9', faceLine: '#E4DACB', chest: '#FFFFFF', earInner: '#EDDFD3',
        tail: '#E5C487', tailLine: '#C7964A', tailRoot: '#C7964A', tailMid: '#E5C487', tailTip: '#FBF4E4', tailAura: '223, 184, 107', eye: '#2A2521'
      };
    case 'apricot':
      return {
        body: '#FFFDF8', bodyLine: '#D9CCB9', faceLine: '#E4DACB', chest: '#FFFFFF', earInner: '#EDDFD3',
        tail: '#E8B6B4', tailLine: '#CE8688', tailRoot: '#CE8688', tailMid: '#E8B6B4', tailTip: '#FBF0EE', tailAura: '230, 166, 168', eye: '#2A2521'
      };
    case 'dai':
      return {
        body: '#FFFDF8', bodyLine: '#D9CCB9', faceLine: '#E4DACB', chest: '#FFFFFF', earInner: '#EDDFD3',
        tail: '#A8C6C8', tailLine: '#6E999E', tailRoot: '#6E999E', tailMid: '#A8C6C8', tailTip: '#EFF6F6', tailAura: '142, 186, 192', eye: '#2A2521'
      };
    case 'maple':
      return {
        body: '#FFFDF8', bodyLine: '#D9CCB9', faceLine: '#E4DACB', chest: '#FFFFFF', earInner: '#EDDFD3',
        tail: '#DF9B78', tailLine: '#BD6442', tailRoot: '#BD6442', tailMid: '#DF9B78', tailTip: '#FBF0E9', tailAura: '217, 139, 102', eye: '#2A2521'
      };
    case 'jade':
      return {
        body: '#FFFDF8', bodyLine: '#D9CCB9', faceLine: '#E4DACB', chest: '#FFFFFF', earInner: '#EDDFD3',
        tail: '#8E939E', tailLine: '#4A4E58', tailRoot: '#4A4E58', tailMid: '#8E939E', tailTip: '#ECEDF0', tailAura: '122, 128, 142', eye: '#2A2521'
      };
    default:
      return {
        body: '#FFFDF8', bodyLine: '#D9CCB9', faceLine: '#E4DACB', chest: '#FFFFFF', earInner: '#EDDFD3',
        tail: '#EAE3D7', tailLine: '#D8CEBE', tailRoot: '#D8CEBE', tailMid: '#EAE3D7', tailTip: '#FAF7F2', tailAura: '216, 206, 190', eye: '#2A2521'
      };
  }
}

export function cushionColor(key: string, night: boolean): string {
  switch (key) {
    case 'none': return night ? 'transparent' : 'transparent';
    case 'reed': return night ? '#2C332D' : '#CDD5C3';
    case 'cinnabar': return night ? '#4A2F29' : '#DDB2A3';
    case 'bamboo': return night ? '#4A4232' : '#E6D7AE';
    case 'lotus': return night ? '#3E4A36' : '#A7BD92';
    case 'brocade': return night ? '#2E3850' : '#3F4C68';
    default: return night ? '#2E2925' : '#E8DDCB';
  }
}
