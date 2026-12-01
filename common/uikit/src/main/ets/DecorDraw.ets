import { cushionColor } from './Decor';

function fillPath(ctx: CanvasRenderingContext2D, d: string, color: string): void {
  ctx.fillStyle = color;
  ctx.fill(new Path2D(d));
}

function strokePath(ctx: CanvasRenderingContext2D, d: string, color: string, width: number): void {
  ctx.strokeStyle = color;
  ctx.lineWidth = width;
  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';
  ctx.stroke(new Path2D(d));
}

export function drawCushion(ctx: CanvasRenderingContext2D, key: string, night: boolean): void {
  ctx.save();
  switch (key) {
    case 'plain': {
      fillPath(ctx, 'M54 172 A46 9 0 1 0 146 172 A46 9 0 1 0 54 172 Z', cushionColor(key, night));
      strokePath(ctx, 'M65 171.6 A35 6.4 0 1 0 135 171.6 A35 6.4 0 1 0 65 171.6 Z', (night ? '#716457' : '#D3C3A8'), 0.9);
      strokePath(ctx, 'M77 171.3 A23 4 0 1 0 123 171.3 A23 4 0 1 0 77 171.3 Z', (night ? '#716457' : '#D3C3A8'), 0.9);
      strokePath(ctx, 'M89 171 A11 1.9 0 1 0 111 171 A11 1.9 0 1 0 89 171 Z', (night ? '#716457' : '#D3C3A8'), 0.9);
      break;
    }
    case 'reed': {
      fillPath(ctx, 'M54 172 A46 9 0 1 0 146 172 A46 9 0 1 0 54 172 Z', cushionColor(key, night));
      strokePath(ctx, 'M65 171.6 A35 6.4 0 1 0 135 171.6 A35 6.4 0 1 0 65 171.6 Z', (night ? '#716457' : '#AEBBA1'), 0.9);
      strokePath(ctx, 'M77 171.3 A23 4 0 1 0 123 171.3 A23 4 0 1 0 77 171.3 Z', (night ? '#716457' : '#AEBBA1'), 0.9);
      strokePath(ctx, 'M89 171 A11 1.9 0 1 0 111 171 A11 1.9 0 1 0 89 171 Z', (night ? '#716457' : '#AEBBA1'), 0.9);
      break;
    }
    case 'cinnabar': {
      fillPath(ctx, 'M54 172 A46 9 0 1 0 146 172 A46 9 0 1 0 54 172 Z', cushionColor(key, night));
      strokePath(ctx, 'M65 171.6 A35 6.4 0 1 0 135 171.6 A35 6.4 0 1 0 65 171.6 Z', (night ? '#716457' : '#C4917F'), 0.9);
      strokePath(ctx, 'M77 171.3 A23 4 0 1 0 123 171.3 A23 4 0 1 0 77 171.3 Z', (night ? '#716457' : '#C4917F'), 0.9);
      strokePath(ctx, 'M89 171 A11 1.9 0 1 0 111 171 A11 1.9 0 1 0 89 171 Z', (night ? '#716457' : '#C4917F'), 0.9);
      break;
    }
    case 'bamboo': {
      fillPath(ctx, 'M58 165 L142 165 L150 179 L50 179 Z', cushionColor(key, night));
      strokePath(ctx, 'M58 165 L142 165 L150 179 L50 179 Z', '#C9B37C', 0.9);
      strokePath(ctx, 'M64.0 165 L57.1 179', '#D2BE8A', 0.7);
      strokePath(ctx, 'M70.0 165 L64.3 179', '#D2BE8A', 0.7);
      strokePath(ctx, 'M76.0 165 L71.4 179', '#D2BE8A', 0.7);
      strokePath(ctx, 'M82.0 165 L78.6 179', '#D2BE8A', 0.7);
      strokePath(ctx, 'M88.0 165 L85.7 179', '#D2BE8A', 0.7);
      strokePath(ctx, 'M94.0 165 L92.9 179', '#D2BE8A', 0.7);
      strokePath(ctx, 'M100.0 165 L100.0 179', '#D2BE8A', 0.7);
      strokePath(ctx, 'M106.0 165 L107.1 179', '#D2BE8A', 0.7);
      strokePath(ctx, 'M112.0 165 L114.3 179', '#D2BE8A', 0.7);
      strokePath(ctx, 'M118.0 165 L121.4 179', '#D2BE8A', 0.7);
      strokePath(ctx, 'M124.0 165 L128.6 179', '#D2BE8A', 0.7);
      strokePath(ctx, 'M130.0 165 L135.7 179', '#D2BE8A', 0.7);
      strokePath(ctx, 'M136.0 165 L142.9 179', '#D2BE8A', 0.7);
      strokePath(ctx, 'M54 172 L146 172', '#B89E62', 1.1);
      break;
    }
    case 'lotus': {
      fillPath(ctx, 'M100 172 L92 163 Q60 163 54 172 Q60 182 100 182 Q140 182 146 172 Q140 163 108 163 Z', cushionColor(key, night));
      strokePath(ctx, 'M100 172 L92 163 Q60 163 54 172 Q60 182 100 182 Q140 182 146 172 Q140 163 108 163 Z', '#86A071', 0.9);
      strokePath(ctx, 'M100 172 L144.0 172.0', '#8DA678', 0.7);
      strokePath(ctx, 'M100 172 L138.1 176.5', '#8DA678', 0.7);
      strokePath(ctx, 'M100 172 L122.0 179.8', '#8DA678', 0.7);
      strokePath(ctx, 'M100 172 L100.0 181.0', '#8DA678', 0.7);
      strokePath(ctx, 'M100 172 L78.0 179.8', '#8DA678', 0.7);
      strokePath(ctx, 'M100 172 L61.9 176.5', '#8DA678', 0.7);
      strokePath(ctx, 'M100 172 L56.0 172.0', '#8DA678', 0.7);
      strokePath(ctx, 'M100 172 L61.9 167.5', '#8DA678', 0.7);
      strokePath(ctx, 'M100 172 L78.0 164.2', '#8DA678', 0.7);
      strokePath(ctx, 'M100 172 L122.0 164.2', '#8DA678', 0.7);
      strokePath(ctx, 'M100 172 L138.1 167.5', '#8DA678', 0.7);
      fillPath(ctx, 'M98.4 172 A1.6 1.6 0 1 0 101.6 172 A1.6 1.6 0 1 0 98.4 172 Z', '#86A071');
      break;
    }
    case 'brocade': {
      fillPath(ctx, 'M56 168 Q56 164 64 164 L136 164 Q144 164 144 168 L144 176 Q144 180 136 180 L64 180 Q56 180 56 176 Z', cushionColor(key, night));
      strokePath(ctx, 'M56 168 Q56 164 64 164 L136 164 Q144 164 144 168 L144 176 Q144 180 136 180 L64 180 Q56 180 56 176 Z', '#B08F55', 1);
      ctx.setLineDash([2, 2]);
      strokePath(ctx, 'M60 172 L140 172', '#B08F55', 0.6);
      ctx.setLineDash([]);
      strokePath(ctx, 'M72 168.5 q2.5 -2.2 5 0 q2.5 -2.2 5 0', '#CDAE73', 0.8);
      strokePath(ctx, 'M76 176.5 q2.5 -2.2 5 0 q2.5 -2.2 5 0', '#CDAE73', 0.8);
      strokePath(ctx, 'M88 168.5 q2.5 -2.2 5 0 q2.5 -2.2 5 0', '#CDAE73', 0.8);
      strokePath(ctx, 'M92 176.5 q2.5 -2.2 5 0 q2.5 -2.2 5 0', '#CDAE73', 0.8);
      strokePath(ctx, 'M104 168.5 q2.5 -2.2 5 0 q2.5 -2.2 5 0', '#CDAE73', 0.8);
      strokePath(ctx, 'M108 176.5 q2.5 -2.2 5 0 q2.5 -2.2 5 0', '#CDAE73', 0.8);
      strokePath(ctx, 'M120 168.5 q2.5 -2.2 5 0 q2.5 -2.2 5 0', '#CDAE73', 0.8);
      strokePath(ctx, 'M124 176.5 q2.5 -2.2 5 0 q2.5 -2.2 5 0', '#CDAE73', 0.8);
      strokePath(ctx, 'M56 172 L51 176', '#B08F55', 0.9);
      fillPath(ctx, 'M49.4 177.5 A1.6 1.6 0 1 0 52.6 177.5 A1.6 1.6 0 1 0 49.4 177.5 Z', '#C2462B');
      strokePath(ctx, 'M144 172 L149 176', '#B08F55', 0.9);
      fillPath(ctx, 'M147.4 177.5 A1.6 1.6 0 1 0 150.6 177.5 A1.6 1.6 0 1 0 147.4 177.5 Z', '#C2462B');
      break;
    }
  }
  ctx.restore();
}

export function drawOrnament(ctx: CanvasRenderingContext2D, key: string, night: boolean): void {
  ctx.save();
  switch (key) {
    case 'censer': {
      fillPath(ctx, 'M30 160 L54 160 A12 7 0 0 1 30 160 Z', (night ? '#A99D90' : '#6E645B'));
      strokePath(ctx, 'M34 165 L32 172 M42 167 L42 172 M50 165 L52 172', (night ? '#A99D90' : '#6E645B'), 1.2);
      ctx.save();
      ctx.globalAlpha *= 0.5;
      strokePath(ctx, 'M42 158 C34 151 49 145 42 136', (night ? '#A99D90' : '#6E645B'), 1);
      ctx.restore();
      break;
    }
    case 'scroll': {
      fillPath(ctx, 'M34 165 L50 165 Q53 165 53 168 Q53 171 50 171 L34 171 Q31 171 31 168 Q31 165 34 165 Z', (night ? '#4A423C' : '#D9CCB9'));
      strokePath(ctx, 'M34 165 L50 165 Q53 165 53 168 Q53 171 50 171 L34 171 Q31 171 31 168 Q31 165 34 165 Z', '#B9A98F', 1);
      fillPath(ctx, 'M28 168 A3 3 0 1 0 34 168 A3 3 0 1 0 28 168 Z', (night ? '#4A423C' : '#D9CCB9'));
      strokePath(ctx, 'M28 168 A3 3 0 1 0 34 168 A3 3 0 1 0 28 168 Z', '#B9A98F', 1);
      fillPath(ctx, 'M50 168 A3 3 0 1 0 56 168 A3 3 0 1 0 50 168 Z', (night ? '#4A423C' : '#D9CCB9'));
      strokePath(ctx, 'M50 168 A3 3 0 1 0 56 168 A3 3 0 1 0 50 168 Z', '#B9A98F', 1);
      break;
    }
    case 'lamp': {
      fillPath(ctx, 'M36 169 h12 v3 h-12 Z', (night ? '#A99D90' : '#6E645B'));
      fillPath(ctx, 'M41 155 h2 v14 h-2 Z', (night ? '#A99D90' : '#6E645B'));
      fillPath(ctx, 'M33 150 A9 9 0 1 0 51 150 A9 9 0 1 0 33 150 Z', 'rgba(194,70,43,0.10)');
      ctx.save();
      ctx.globalAlpha *= 0.85;
      fillPath(ctx, 'M42 140 C41 145 36 149 39 153 Q42 157 45 153 C48 149 43 145 42 140 Z', '#C2462B');
      ctx.restore();
      break;
    }
    case 'tea': {
      fillPath(ctx, 'M31 171 A11 2.2 0 1 0 53 171 A11 2.2 0 1 0 31 171 Z', (night ? '#4A423C' : '#D9CCB9'));
      strokePath(ctx, 'M31 171 A11 2.2 0 1 0 53 171 A11 2.2 0 1 0 31 171 Z', '#B9A98F', 0.8);
      fillPath(ctx, 'M33.5 159 L50.5 159 Q49.5 169.5 42 169.5 Q34.5 169.5 33.5 159 Z', '#CFE0D6');
      strokePath(ctx, 'M33.5 159 L50.5 159 Q49.5 169.5 42 169.5 Q34.5 169.5 33.5 159 Z', '#93AE9F', 1);
      fillPath(ctx, 'M33.5 159 A8.5 1.6 0 1 0 50.5 159 A8.5 1.6 0 1 0 33.5 159 Z', '#B9915F');
      ctx.save();
      ctx.globalAlpha *= 0.45;
      strokePath(ctx, 'M39 155 C37 151 41 149 39 145', (night ? '#A99D90' : '#6E645B'), 0.9);
      ctx.restore();
      ctx.save();
      ctx.globalAlpha *= 0.35;
      strokePath(ctx, 'M45 155 C43 151 47 149 45 145', (night ? '#A99D90' : '#6E645B'), 0.9);
      ctx.restore();
      break;
    }
    case 'inkstone': {
      fillPath(ctx, 'M29 166 Q29 163 32 163 L52 163 Q55 163 55 166 L55 172 L29 172 Z', (night ? '#655B51' : '#3A342E'));
      fillPath(ctx, 'M33 166.5 A5 1.8 0 1 0 43 166.5 A5 1.8 0 1 0 33 166.5 Z', (night ? '#302923' : '#16130F'));
      strokePath(ctx, 'M46 165 L52 165', (night ? '#A99D90' : '#5A514A'), 1);
      strokePath(ctx, 'M30 160 L54 152', (night ? '#B89A62' : '#8A6A33'), 2);
      strokePath(ctx, 'M54 152 L58 150.6', (night ? '#B9AD9E' : '#2A2521'), 2.4);
      strokePath(ctx, 'M34 160 L37 157 L40 159.5 L43 155.5 L46 159', (night ? '#A99D90' : '#6E645B'), 1);
      break;
    }
    case 'plum': {
      strokePath(ctx, 'M42 141 C40 130 34 122 29 112', (night ? '#A58B70' : '#5E4630'), 1.4);
      strokePath(ctx, 'M38 128 C43 124 47 121 52 115', (night ? '#A58B70' : '#5E4630'), 1.1);
      strokePath(ctx, 'M33 119 C30 117 28 117 26 118', (night ? '#A58B70' : '#5E4630'), 0.9);
      fillPath(ctx, 'M26.6 112 A2.4 2.4 0 1 0 31.4 112 A2.4 2.4 0 1 0 26.6 112 Z', '#D9786A');
      fillPath(ctx, 'M28.16 112 A0.84 0.84 0 1 0 29.84 112 A0.84 0.84 0 1 0 28.16 112 Z', '#F3D27A');
      fillPath(ctx, 'M49.8 115 A2.2 2.2 0 1 0 54.2 115 A2.2 2.2 0 1 0 49.8 115 Z', '#D9786A');
      fillPath(ctx, 'M51.23 115 A0.77 0.77 0 1 0 52.77 115 A0.77 0.77 0 1 0 51.23 115 Z', '#F3D27A');
      fillPath(ctx, 'M44 120 A2 2 0 1 0 48 120 A2 2 0 1 0 44 120 Z', '#D9786A');
      fillPath(ctx, 'M45.3 120 A0.7 0.7 0 1 0 46.7 120 A0.7 0.7 0 1 0 45.3 120 Z', '#F3D27A');
      fillPath(ctx, 'M32.2 121 A1.8 1.8 0 1 0 35.8 121 A1.8 1.8 0 1 0 32.2 121 Z', '#D9786A');
      fillPath(ctx, 'M33.37 121 A0.63 0.63 0 1 0 34.63 121 A0.63 0.63 0 1 0 33.37 121 Z', '#F3D27A');
      fillPath(ctx, 'M24.4 118 A1.6 1.6 0 1 0 27.6 118 A1.6 1.6 0 1 0 24.4 118 Z', '#D9786A');
      fillPath(ctx, 'M25.44 118 A0.56 0.56 0 1 0 26.56 118 A0.56 0.56 0 1 0 25.44 118 Z', '#F3D27A');
      fillPath(ctx, 'M38.3 131 A1.7 1.7 0 1 0 41.7 131 A1.7 1.7 0 1 0 38.3 131 Z', '#D9786A');
      fillPath(ctx, 'M39.41 131 A0.59 0.59 0 1 0 40.59 131 A0.59 0.59 0 1 0 39.41 131 Z', '#F3D27A');
      fillPath(ctx, 'M38.5 172 Q33 165 35.5 155 Q37.5 148 40 146 L40 142 L44 142 L44 146 Q46.5 148 48.5 155 Q51 165 45.5 172 Z', '#E4ECEE');
      strokePath(ctx, 'M38.5 172 Q33 165 35.5 155 Q37.5 148 40 146 L40 142 L44 142 L44 146 Q46.5 148 48.5 155 Q51 165 45.5 172 Z', '#9FB0B8', 1);
      strokePath(ctx, 'M36.3 158 Q42 160.5 47.7 158', '#6F8FA6', 1.2);
      strokePath(ctx, 'M36.8 163 Q42 165.2 47.2 163', '#6F8FA6', 0.8);
      break;
    }
    case 'pine': {
      fillPath(ctx, 'M31 163 L53 163 L50.5 172 L33.5 172 Z', '#8C5A3C');
      fillPath(ctx, 'M30 162 L54 162 L54 164.5 L30 164.5 Z', '#A06A48');
      strokePath(ctx, 'M42 163 C40 156 35 152 38 146 C40 142 45 141 46 136', (night ? '#A58B70' : '#5E4630'), 2.4);
      fillPath(ctx, 'M26 146.5 A8.5 4 0 1 0 43 146.5 A8.5 4 0 1 0 26 146.5 Z', '#6F8B5E');
      fillPath(ctx, 'M39.5 138 A9.5 4.5 0 1 0 58.5 138 A9.5 4.5 0 1 0 39.5 138 Z', '#7C9868');
      fillPath(ctx, 'M34.5 129.5 A6.5 3.2 0 1 0 47.5 129.5 A6.5 3.2 0 1 0 34.5 129.5 Z', '#6F8B5E');
      ctx.save();
      ctx.globalAlpha *= 0.6;
      strokePath(ctx, 'M29 146.5 L40 146.5 M42 138 L56 138 M37 129.5 L45 129.5', (night ? '#9BB48C' : '#5C7550'), 0.6);
      ctx.restore();
      break;
    }
  }
  ctx.restore();
}

