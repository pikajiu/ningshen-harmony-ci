export interface DecorItem {
  key: string;
  name: string;
  line: string;
  cost: number;
  unlockTails: number;
  swatch: string;
}

export const COATS: DecorItem[] = [
  { key: 'snow', name: '雪白', line: '初见时的样子', cost: 0, unlockTails: 1, swatch: '#EEE4D4' },
  { key: 'moon', name: '月白', line: '像月光落在雪上', cost: 0, unlockTails: 3, swatch: '#E3E7E5' },
  { key: 'ash', name: '霜灰', line: '清晨窗上的薄霜', cost: 0, unlockTails: 6, swatch: '#D7CFC4' },
  { key: 'autumn', name: '秋金', line: '九尾时的一身秋光', cost: 0, unlockTails: 9, swatch: '#ECD2AA' },
  { key: 'apricot', name: '杏花', line: '春雨后的第一枝', cost: 400, unlockTails: 1, swatch: '#F6DACF' },
  { key: 'dai', name: '青黛', line: '远山的颜色', cost: 400, unlockTails: 1, swatch: '#C6D2D7' },
  { key: 'maple', name: '丹枫', line: '秋山里的一点红', cost: 600, unlockTails: 1, swatch: '#DE8C52' },
  { key: 'jade', name: '墨玉', line: '夜读时的模样', cost: 900, unlockTails: 1, swatch: '#36302C' },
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
  eye: string;
}

export function coatColors(key: string): CoatColors {
  switch (key) {
    case 'moon':
      return { body: '#F7F7F3', bodyLine: '#C9CFCC', faceLine: '#DADFDC', chest: '#FFFFFF', earInner: '#E4E3E6', tail: '#E3E7E5', tailLine: '#AEB8B5', eye: '#2A2521' };
    case 'ash':
      return { body: '#EEEAE4', bodyLine: '#BDB3A7', faceLine: '#D3CBC1', chest: '#F8F5F0', earInner: '#E0D6CE', tail: '#D7CFC4', tailLine: '#A3978A', eye: '#2A2521' };
    case 'autumn':
      return { body: '#FFF8EE', bodyLine: '#D9C3A0', faceLine: '#E8D7BC', chest: '#FFFDF7', earInner: '#F1D9C3', tail: '#ECD2AA', tailLine: '#C29A63', eye: '#2A2521' };
    case 'apricot':
      return { body: '#FCEFE9', bodyLine: '#E3C1B3', faceLine: '#ECD3C8', chest: '#FFFFFF', earInner: '#F3C8BE', tail: '#F6DACF', tailLine: '#D9A897', eye: '#2A2521' };
    case 'dai':
      return { body: '#E2E8EA', bodyLine: '#A3B2B8', faceLine: '#BFCACE', chest: '#F7FAFA', earInner: '#C8D3D8', tail: '#C6D2D7', tailLine: '#8D9EA6', eye: '#2A2521' };
    case 'maple':
      return { body: '#E39A62', bodyLine: '#BF7642', faceLine: '#CC8452', chest: '#FFF7EE', earInner: '#6B4532', tail: '#DE8C52', tailLine: '#B4693A', eye: '#2A2521' };
    case 'jade':
      return { body: '#3D3733', bodyLine: '#25201D', faceLine: '#514842', chest: '#E7DECF', earInner: '#665B52', tail: '#36302C', tailLine: '#1F1B18', eye: '#E7DECF' };
    default:
      return { body: '#FFFDF8', bodyLine: '#D9CCB9', faceLine: '#E4DACB', chest: '#FFFFFF', earInner: '#EDDFD3', tail: '#EEE4D4', tailLine: '#C9B9A2', eye: '#2A2521' };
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
