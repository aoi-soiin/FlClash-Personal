import 'dart:async';
import 'dart:math' as math;

import 'package:fl_clash/widgets/outbound_info_reveal.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:vector_graphics/vector_graphics.dart';

part 'local_country_flag_motion.dart';

enum CountryFlagSignalState { none, probing, failed }

const _flagHeightFraction = 0.68;
const _flagCorner = 3.0;

class LocalFlagAsset {
  const LocalFlagAsset(
    this.path,
    this.canvasWidth,
    this.canvasHeight,
    this.left,
    this.top,
    this.width,
    this.height,
  );

  const LocalFlagAsset.vector(this.path, this.width, this.height)
    : canvasWidth = width,
      canvasHeight = height,
      left = 0,
      top = 0;

  final String path;
  final double canvasWidth;
  final double canvasHeight;
  final double left;
  final double top;
  final double width;
  final double height;
}

const localCountryFlags = <String, LocalFlagAsset>{
  'AR': LocalFlagAsset('assets/images/flags/ar.png', 144, 144, 0, 24, 143, 96),
  'AU': LocalFlagAsset('assets/images/flags/au.png', 144, 144, 0, 24, 143, 96),
  'BR': LocalFlagAsset('assets/images/flags/br.png', 144, 144, 0, 22, 144, 100),
  'CN': LocalFlagAsset('assets/images/flags/cn.png', 270, 180, 0, 0, 270, 180),
  'DE': LocalFlagAsset('assets/images/flags/de.png', 144, 144, 0, 26, 144, 92),
  'ES': LocalFlagAsset('assets/images/flags/es.png', 144, 144, 1, 25, 140, 94),
  'EU': LocalFlagAsset('assets/images/flags/eu.png', 144, 144, 0, 24, 144, 96),
  'GB': LocalFlagAsset('assets/images/flags/gb.png', 144, 144, 2, 26, 139, 93),
  'HK': LocalFlagAsset('assets/images/flags/hk.png', 144, 144, 1, 25, 142, 95),
  'IN': LocalFlagAsset('assets/images/flags/in.png', 144, 144, 0, 24, 143, 96),
  'JP': LocalFlagAsset('assets/images/flags/jp.png', 144, 144, 4, 27, 136, 90),
  'KP': LocalFlagAsset('assets/images/flags/kp.png', 144, 144, 1, 24, 142, 96),
  'KR': LocalFlagAsset('assets/images/flags/kr.png', 144, 144, 5, 27, 135, 90),
  'MO': LocalFlagAsset('assets/images/flags/mo.png', 144, 144, 0, 24, 144, 96),
  'MY': LocalFlagAsset('assets/images/flags/my.png', 144, 144, 0, 36, 144, 72),
  'NG': LocalFlagAsset('assets/images/flags/ng.png', 144, 144, 0, 25, 143, 95),
  'NL': LocalFlagAsset('assets/images/flags/nl.png', 144, 144, 0, 25, 143, 94),
  'PH': LocalFlagAsset('assets/images/flags/ph.png', 144, 144, 0, 36, 144, 72),
  'PL': LocalFlagAsset('assets/images/flags/pl.png', 144, 144, 0, 24, 143, 96),
  'RU': LocalFlagAsset('assets/images/flags/ru.png', 144, 144, 0, 24, 143, 96),
  'SG': LocalFlagAsset('assets/images/flags/sg.png', 144, 144, 3, 26, 138, 92),
  'TH': LocalFlagAsset('assets/images/flags/th.png', 144, 144, 0, 24, 143, 96),
  'TR': LocalFlagAsset('assets/images/flags/tr.png', 144, 144, 0, 25, 143, 94),
  'TW': LocalFlagAsset('assets/images/flags/tw.png', 108, 108, 0, 18, 108, 72),
  'US': LocalFlagAsset('assets/images/flags/us.png', 108, 108, 0, 15, 108, 75),
  'AD': LocalFlagAsset.vector('assets/images/flags/ad.svg.vec', 1000, 700),
  'AE': LocalFlagAsset.vector('assets/images/flags/ae.svg.vec', 6, 3),
  'AF': LocalFlagAsset.vector('assets/images/flags/af.svg.vec', 900, 600),
  'AG': LocalFlagAsset.vector('assets/images/flags/ag.svg.vec', 138, 92),
  'AI': LocalFlagAsset.vector('assets/images/flags/ai.svg.vec', 1200, 600),
  'AL': LocalFlagAsset.vector('assets/images/flags/al.svg.vec', 980, 700),
  'AM': LocalFlagAsset.vector('assets/images/flags/am.svg.vec', 6, 3),
  'AO': LocalFlagAsset.vector('assets/images/flags/ao.svg.vec', 900, 600),
  'AQ': LocalFlagAsset.vector('assets/images/flags/aq.svg.vec', 900, 600),
  'AS': LocalFlagAsset.vector('assets/images/flags/as.svg.vec', 1000, 500),
  'AT': LocalFlagAsset.vector('assets/images/flags/at.svg.vec', 9, 6),
  'AW': LocalFlagAsset.vector('assets/images/flags/aw.svg.vec', 27, 18),
  'AX': LocalFlagAsset.vector('assets/images/flags/ax.svg.vec', 26, 17),
  'AZ': LocalFlagAsset.vector('assets/images/flags/az.svg.vec', 1200, 600),
  'BA': LocalFlagAsset.vector('assets/images/flags/ba.svg.vec', 16, 8),
  'BB': LocalFlagAsset.vector('assets/images/flags/bb.svg.vec', 24000, 16000),
  'BD': LocalFlagAsset.vector('assets/images/flags/bd.svg.vec', 20, 12),
  'BE': LocalFlagAsset.vector('assets/images/flags/be.svg.vec', 45, 39),
  'BF': LocalFlagAsset.vector('assets/images/flags/bf.svg.vec', 900, 600),
  'BG': LocalFlagAsset.vector('assets/images/flags/bg.svg.vec', 5, 3),
  'BH': LocalFlagAsset.vector('assets/images/flags/bh.svg.vec', 1500, 900),
  'BI': LocalFlagAsset.vector('assets/images/flags/bi.svg.vec', 500, 300),
  'BJ': LocalFlagAsset.vector('assets/images/flags/bj.svg.vec', 3, 2),
  'BL': LocalFlagAsset.vector('assets/images/flags/bl.svg.vec', 3, 2),
  'BM': LocalFlagAsset.vector('assets/images/flags/bm.svg.vec', 1000, 500),
  'BN': LocalFlagAsset.vector('assets/images/flags/bn.svg.vec', 1440, 720),
  'BO': LocalFlagAsset.vector(
    'assets/images/flags/bo.svg.vec',
    291.042,
    198.438,
  ),
  'BQ': LocalFlagAsset.vector('assets/images/flags/bq.svg.vec', 9, 6),
  'BS': LocalFlagAsset.vector('assets/images/flags/bs.svg.vec', 6, 3),
  'BT': LocalFlagAsset.vector('assets/images/flags/bt.svg.vec', 900, 600),
  'BV': LocalFlagAsset.vector('assets/images/flags/bv.svg.vec', 22, 16),
  'BW': LocalFlagAsset.vector('assets/images/flags/bw.svg.vec', 36, 24),
  'BY': LocalFlagAsset.vector('assets/images/flags/by.svg.vec', 900, 450),
  'BZ': LocalFlagAsset.vector('assets/images/flags/bz.svg.vec', 1000, 600),
  'CA': LocalFlagAsset.vector('assets/images/flags/ca.svg.vec', 9600, 4800),
  'CC': LocalFlagAsset.vector('assets/images/flags/cc.svg.vec', 10080, 5040),
  'CD': LocalFlagAsset.vector('assets/images/flags/cd.svg.vec', 800, 600),
  'CF': LocalFlagAsset.vector('assets/images/flags/cf.svg.vec', 12, 8),
  'CG': LocalFlagAsset.vector('assets/images/flags/cg.svg.vec', 3, 2),
  'CH': LocalFlagAsset.vector('assets/images/flags/ch.svg.vec', 32, 32),
  'CI': LocalFlagAsset.vector('assets/images/flags/ci.svg.vec', 3, 2),
  'CK': LocalFlagAsset.vector('assets/images/flags/ck.svg.vec', 9600, 4800),
  'CL': LocalFlagAsset.vector('assets/images/flags/cl.svg.vec', 24, 16),
  'CM': LocalFlagAsset.vector('assets/images/flags/cm.svg.vec', 90, 60),
  'CO': LocalFlagAsset.vector('assets/images/flags/co.svg.vec', 6, 4),
  'CR': LocalFlagAsset.vector('assets/images/flags/cr.svg.vec', 1000, 600),
  'CU': LocalFlagAsset.vector('assets/images/flags/cu.svg.vec', 800, 400),
  'CV': LocalFlagAsset.vector('assets/images/flags/cv.svg.vec', 510, 300),
  'CW': LocalFlagAsset.vector('assets/images/flags/cw.svg.vec', 54, 36),
  'CX': LocalFlagAsset.vector('assets/images/flags/cx.svg.vec', 1000, 500),
  'CY': LocalFlagAsset.vector('assets/images/flags/cy.svg.vec', 900, 600),
  'CZ': LocalFlagAsset.vector('assets/images/flags/cz.svg.vec', 900, 600),
  'DJ': LocalFlagAsset.vector('assets/images/flags/dj.svg.vec', 15, 10),
  'DK': LocalFlagAsset.vector('assets/images/flags/dk.svg.vec', 370, 280),
  'DM': LocalFlagAsset.vector('assets/images/flags/dm.svg.vec', 1200, 600),
  'DO': LocalFlagAsset.vector('assets/images/flags/do.svg.vec', 900, 600),
  'DZ': LocalFlagAsset.vector('assets/images/flags/dz.svg.vec', 900, 600),
  'EC': LocalFlagAsset.vector('assets/images/flags/ec.svg.vec', 1440, 960),
  'EE': LocalFlagAsset.vector('assets/images/flags/ee.svg.vec', 33, 21),
  'EG': LocalFlagAsset.vector('assets/images/flags/eg.svg.vec', 900, 600),
  'EH': LocalFlagAsset.vector('assets/images/flags/eh.svg.vec', 600, 300),
  'ER': LocalFlagAsset.vector('assets/images/flags/er.svg.vec', 14400, 7200),
  'ET': LocalFlagAsset.vector('assets/images/flags/et.svg.vec', 720, 360),
  'FI': LocalFlagAsset.vector('assets/images/flags/fi.svg.vec', 1800, 1100),
  'FJ': LocalFlagAsset.vector('assets/images/flags/fj.svg.vec', 1200, 600),
  'FK': LocalFlagAsset.vector('assets/images/flags/fk.svg.vec', 1200, 600),
  'FM': LocalFlagAsset.vector('assets/images/flags/fm.svg.vec', 38, 20),
  'FO': LocalFlagAsset.vector('assets/images/flags/fo.svg.vec', 22, 16),
  'FR': LocalFlagAsset.vector('assets/images/flags/fr.svg.vec', 3, 2),
  'GA': LocalFlagAsset.vector('assets/images/flags/ga.svg.vec', 400, 300),
  'GB-ENG': LocalFlagAsset.vector('assets/images/flags/gb-eng.svg.vec', 25, 15),
  'GB-NIR': LocalFlagAsset.vector('assets/images/flags/gb-nir.svg.vec', 60, 30),
  'GB-SCT': LocalFlagAsset.vector('assets/images/flags/gb-sct.svg.vec', 5, 3),
  'GB-WLS': LocalFlagAsset.vector(
    'assets/images/flags/gb-wls.svg.vec',
    830,
    498,
  ),
  'GD': LocalFlagAsset.vector('assets/images/flags/gd.svg.vec', 500, 300),
  'GE': LocalFlagAsset.vector('assets/images/flags/ge.svg.vec', 300, 200),
  'GF': LocalFlagAsset.vector('assets/images/flags/gf.svg.vec', 3, 2),
  'GG': LocalFlagAsset.vector('assets/images/flags/gg.svg.vec', 36, 24),
  'GH': LocalFlagAsset.vector('assets/images/flags/gh.svg.vec', 450, 300),
  'GI': LocalFlagAsset.vector('assets/images/flags/gi.svg.vec', 512, 256),
  'GL': LocalFlagAsset.vector('assets/images/flags/gl.svg.vec', 18, 12),
  'GM': LocalFlagAsset.vector('assets/images/flags/gm.svg.vec', 27, 18),
  'GN': LocalFlagAsset.vector('assets/images/flags/gn.svg.vec', 3, 2),
  'GP': LocalFlagAsset.vector('assets/images/flags/gp.svg.vec', 3, 2),
  'GQ': LocalFlagAsset.vector('assets/images/flags/gq.svg.vec', 3600, 2400),
  'GR': LocalFlagAsset.vector('assets/images/flags/gr.svg.vec', 27, 18),
  'GS': LocalFlagAsset.vector('assets/images/flags/gs.svg.vec', 750, 375),
  'GT': LocalFlagAsset.vector('assets/images/flags/gt.svg.vec', 960, 600),
  'GU': LocalFlagAsset.vector('assets/images/flags/gu.svg.vec', 216958, 116417),
  'GW': LocalFlagAsset.vector('assets/images/flags/gw.svg.vec', 12, 6),
  'GY': LocalFlagAsset.vector('assets/images/flags/gy.svg.vec', 500, 300),
  'HM': LocalFlagAsset.vector('assets/images/flags/hm.svg.vec', 10080, 5040),
  'HN': LocalFlagAsset.vector('assets/images/flags/hn.svg.vec', 1260, 630),
  'HR': LocalFlagAsset.vector('assets/images/flags/hr.svg.vec', 1200, 600),
  'HT': LocalFlagAsset.vector('assets/images/flags/ht.svg.vec', 1000, 600),
  'HU': LocalFlagAsset.vector('assets/images/flags/hu.svg.vec', 6, 3),
  'ID': LocalFlagAsset.vector('assets/images/flags/id.svg.vec', 3, 2),
  'IE': LocalFlagAsset.vector('assets/images/flags/ie.svg.vec', 6, 3),
  'IL': LocalFlagAsset.vector('assets/images/flags/il.svg.vec', 1100, 800),
  'IM': LocalFlagAsset.vector('assets/images/flags/im.svg.vec', 600, 300),
  'IO': LocalFlagAsset.vector('assets/images/flags/io.svg.vec', 600, 300),
  'IQ': LocalFlagAsset.vector('assets/images/flags/iq.svg.vec', 900, 600),
  'IR': LocalFlagAsset.vector('assets/images/flags/ir.svg.vec', 630, 360),
  'IS': LocalFlagAsset.vector('assets/images/flags/is.svg.vec', 25, 18),
  'IT': LocalFlagAsset.vector('assets/images/flags/it.svg.vec', 3, 2),
  'JE': LocalFlagAsset.vector('assets/images/flags/je.svg.vec', 30, 18),
  'JM': LocalFlagAsset.vector('assets/images/flags/jm.svg.vec', 12, 6),
  'JO': LocalFlagAsset.vector('assets/images/flags/jo.svg.vec', 840, 420),
  'KE': LocalFlagAsset.vector('assets/images/flags/ke.svg.vec', 240, 160),
  'KG': LocalFlagAsset.vector('assets/images/flags/kg.svg.vec', 1000, 600),
  'KH': LocalFlagAsset.vector('assets/images/flags/kh.svg.vec', 625, 400),
  'KI': LocalFlagAsset.vector('assets/images/flags/ki.svg.vec', 600, 300),
  'KM': LocalFlagAsset.vector('assets/images/flags/km.svg.vec', 500, 300),
  'KN': LocalFlagAsset.vector('assets/images/flags/kn.svg.vec', 750, 500),
  'KW': LocalFlagAsset.vector('assets/images/flags/kw.svg.vec', 12, 6),
  'KY': LocalFlagAsset.vector('assets/images/flags/ky.svg.vec', 1200, 600),
  'KZ': LocalFlagAsset.vector('assets/images/flags/kz.svg.vec', 2000, 1000),
  'LA': LocalFlagAsset.vector('assets/images/flags/la.svg.vec', 6, 4),
  'LB': LocalFlagAsset.vector('assets/images/flags/lb.svg.vec', 750, 500),
  'LC': LocalFlagAsset.vector('assets/images/flags/lc.svg.vec', 600, 300),
  'LI': LocalFlagAsset.vector('assets/images/flags/li.svg.vec', 1000, 600),
  'LK': LocalFlagAsset.vector('assets/images/flags/lk.svg.vec', 1200, 600),
  'LR': LocalFlagAsset.vector('assets/images/flags/lr.svg.vec', 209, 110),
  'LS': LocalFlagAsset.vector('assets/images/flags/ls.svg.vec', 450, 300),
  'LT': LocalFlagAsset.vector('assets/images/flags/lt.svg.vec', 5, 3),
  'LU': LocalFlagAsset.vector('assets/images/flags/lu.svg.vec', 10, 6),
  'LV': LocalFlagAsset.vector('assets/images/flags/lv.svg.vec', 6, 3),
  'LY': LocalFlagAsset.vector('assets/images/flags/ly.svg.vec', 960, 480),
  'MA': LocalFlagAsset.vector('assets/images/flags/ma.svg.vec', 9, 6),
  'MC': LocalFlagAsset.vector('assets/images/flags/mc.svg.vec', 5, 4),
  'MD': LocalFlagAsset.vector('assets/images/flags/md.svg.vec', 1800, 900),
  'ME': LocalFlagAsset.vector('assets/images/flags/me.svg.vec', 640, 320),
  'MF': LocalFlagAsset.vector('assets/images/flags/mf.svg.vec', 3, 2),
  'MG': LocalFlagAsset.vector('assets/images/flags/mg.svg.vec', 3, 2),
  'MH': LocalFlagAsset.vector('assets/images/flags/mh.svg.vec', 57, 30),
  'MK': LocalFlagAsset.vector('assets/images/flags/mk.svg.vec', 280, 140),
  'ML': LocalFlagAsset.vector('assets/images/flags/ml.svg.vec', 450, 300),
  'MM': LocalFlagAsset.vector('assets/images/flags/mm.svg.vec', 18, 12),
  'MN': LocalFlagAsset.vector('assets/images/flags/mn.svg.vec', 1200, 600),
  'MP': LocalFlagAsset.vector(
    'assets/images/flags/mp.svg.vec',
    291.042,
    145.521,
  ),
  'MQ': LocalFlagAsset.vector('assets/images/flags/mq.svg.vec', 3, 2),
  'MR': LocalFlagAsset.vector('assets/images/flags/mr.svg.vec', 3000, 2000),
  'MS': LocalFlagAsset.vector('assets/images/flags/ms.svg.vec', 1200, 600),
  'MT': LocalFlagAsset.vector('assets/images/flags/mt.svg.vec', 900, 600),
  'MU': LocalFlagAsset.vector('assets/images/flags/mu.svg.vec', 6, 4),
  'MV': LocalFlagAsset.vector('assets/images/flags/mv.svg.vec', 720, 480),
  'MW': LocalFlagAsset.vector('assets/images/flags/mw.svg.vec', 450, 300),
  'MX': LocalFlagAsset.vector('assets/images/flags/mx.svg.vec', 980, 560),
  'MZ': LocalFlagAsset.vector('assets/images/flags/mz.svg.vec', 900, 600),
  'NA': LocalFlagAsset.vector('assets/images/flags/na.svg.vec', 90, 60),
  'NC': LocalFlagAsset.vector('assets/images/flags/nc.svg.vec', 3, 2),
  'NE': LocalFlagAsset.vector('assets/images/flags/ne.svg.vec', 700, 600),
  'NF': LocalFlagAsset.vector('assets/images/flags/nf.svg.vec', 920, 460),
  'NI': LocalFlagAsset.vector('assets/images/flags/ni.svg.vec', 1000, 600),
  'NO': LocalFlagAsset.vector('assets/images/flags/no.svg.vec', 22, 16),
  'NP': LocalFlagAsset.vector('assets/images/flags/np.svg.vec', 71.571, 87.246),
  'NR': LocalFlagAsset.vector('assets/images/flags/nr.svg.vec', 600, 300),
  'NU': LocalFlagAsset.vector('assets/images/flags/nu.svg.vec', 120, 60),
  'NZ': LocalFlagAsset.vector('assets/images/flags/nz.svg.vec', 1200, 600),
  'OM': LocalFlagAsset.vector('assets/images/flags/om.svg.vec', 1200, 600),
  'PA': LocalFlagAsset.vector('assets/images/flags/pa.svg.vec', 900, 600),
  'PE': LocalFlagAsset.vector('assets/images/flags/pe.svg.vec', 900, 600),
  'PF': LocalFlagAsset.vector('assets/images/flags/pf.svg.vec', 600, 400),
  'PG': LocalFlagAsset.vector('assets/images/flags/pg.svg.vec', 768, 576),
  'PK': LocalFlagAsset.vector('assets/images/flags/pk.svg.vec', 120, 80),
  'PM': LocalFlagAsset.vector('assets/images/flags/pm.svg.vec', 3, 2),
  'PN': LocalFlagAsset.vector('assets/images/flags/pn.svg.vec', 30, 15),
  'PR': LocalFlagAsset.vector('assets/images/flags/pr.svg.vec', 900, 600),
  'PS': LocalFlagAsset.vector('assets/images/flags/ps.svg.vec', 6, 3),
  'PT': LocalFlagAsset.vector('assets/images/flags/pt.svg.vec', 600, 400),
  'PW': LocalFlagAsset.vector('assets/images/flags/pw.svg.vec', 16, 10),
  'PY': LocalFlagAsset.vector('assets/images/flags/py.svg.vec', 1200, 660),
  'QA': LocalFlagAsset.vector('assets/images/flags/qa.svg.vec', 1400, 550),
  'RE': LocalFlagAsset.vector('assets/images/flags/re.svg.vec', 3, 2),
  'RO': LocalFlagAsset.vector('assets/images/flags/ro.svg.vec', 3, 2),
  'RS': LocalFlagAsset.vector('assets/images/flags/rs.svg.vec', 756.13, 504.09),
  'RW': LocalFlagAsset.vector('assets/images/flags/rw.svg.vec', 1080, 720),
  'SA': LocalFlagAsset.vector('assets/images/flags/sa.svg.vec', 900, 600),
  'SB': LocalFlagAsset.vector('assets/images/flags/sb.svg.vec', 800, 400),
  'SC': LocalFlagAsset.vector('assets/images/flags/sc.svg.vec', 900, 450),
  'SD': LocalFlagAsset.vector('assets/images/flags/sd.svg.vec', 12, 6),
  'SE': LocalFlagAsset.vector('assets/images/flags/se.svg.vec', 16, 10),
  'SH': LocalFlagAsset.vector('assets/images/flags/sh.svg.vec', 60, 30),
  'SI': LocalFlagAsset.vector('assets/images/flags/si.svg.vec', 12, 6),
  'SJ': LocalFlagAsset.vector('assets/images/flags/sj.svg.vec', 22, 16),
  'SK': LocalFlagAsset.vector('assets/images/flags/sk.svg.vec', 900, 600),
  'SL': LocalFlagAsset.vector('assets/images/flags/sl.svg.vec', 9, 6),
  'SM': LocalFlagAsset.vector('assets/images/flags/sm.svg.vec', 800, 600),
  'SN': LocalFlagAsset.vector('assets/images/flags/sn.svg.vec', 900, 600),
  'SO': LocalFlagAsset.vector('assets/images/flags/so.svg.vec', 81, 54),
  'SR': LocalFlagAsset.vector('assets/images/flags/sr.svg.vec', 900, 600),
  'SS': LocalFlagAsset.vector('assets/images/flags/ss.svg.vec', 20, 10),
  'ST': LocalFlagAsset.vector('assets/images/flags/st.svg.vec', 2800, 1400),
  'SV': LocalFlagAsset.vector('assets/images/flags/sv.svg.vec', 1005, 567),
  'SX': LocalFlagAsset.vector('assets/images/flags/sx.svg.vec', 675, 450),
  'SY': LocalFlagAsset.vector('assets/images/flags/sy.svg.vec', 900, 600),
  'SZ': LocalFlagAsset.vector('assets/images/flags/sz.svg.vec', 900, 600),
  'TC': LocalFlagAsset.vector('assets/images/flags/tc.svg.vec', 9600, 4800),
  'TD': LocalFlagAsset.vector('assets/images/flags/td.svg.vec', 3, 2),
  'TF': LocalFlagAsset.vector('assets/images/flags/tf.svg.vec', 600, 400),
  'TG': LocalFlagAsset.vector('assets/images/flags/tg.svg.vec', 809, 500),
  'TJ': LocalFlagAsset.vector('assets/images/flags/tj.svg.vec', 1400, 700),
  'TK': LocalFlagAsset.vector('assets/images/flags/tk.svg.vec', 1800, 900),
  'TL': LocalFlagAsset.vector('assets/images/flags/tl.svg.vec', 1200, 600),
  'TM': LocalFlagAsset.vector('assets/images/flags/tm.svg.vec', 900, 600),
  'TN': LocalFlagAsset.vector('assets/images/flags/tn.svg.vec', 120, 80),
  'TO': LocalFlagAsset.vector('assets/images/flags/to.svg.vec', 96, 48),
  'TT': LocalFlagAsset.vector('assets/images/flags/tt.svg.vec', 30, 18),
  'TV': LocalFlagAsset.vector('assets/images/flags/tv.svg.vec', 1200, 600),
  'TZ': LocalFlagAsset.vector('assets/images/flags/tz.svg.vec', 72, 48),
  'UA': LocalFlagAsset.vector('assets/images/flags/ua.svg.vec', 3, 2),
  'UG': LocalFlagAsset.vector('assets/images/flags/ug.svg.vec', 900, 600),
  'UM': LocalFlagAsset.vector('assets/images/flags/um.svg.vec', 7410, 3900),
  'UY': LocalFlagAsset.vector('assets/images/flags/uy.svg.vec', 945, 630),
  'UZ': LocalFlagAsset.vector('assets/images/flags/uz.svg.vec', 500, 250),
  'VA': LocalFlagAsset.vector('assets/images/flags/va.svg.vec', 2500, 2500),
  'VC': LocalFlagAsset.vector('assets/images/flags/vc.svg.vec', 192, 128),
  'VE': LocalFlagAsset.vector('assets/images/flags/ve.svg.vec', 180, 120),
  'VG': LocalFlagAsset.vector('assets/images/flags/vg.svg.vec', 1200, 600),
  'VI': LocalFlagAsset.vector('assets/images/flags/vi.svg.vec', 1275, 850),
  'VN': LocalFlagAsset.vector('assets/images/flags/vn.svg.vec', 30, 20),
  'VU': LocalFlagAsset.vector('assets/images/flags/vu.svg.vec', 950, 570),
  'WF': LocalFlagAsset.vector('assets/images/flags/wf.svg.vec', 150, 100),
  'WS': LocalFlagAsset.vector('assets/images/flags/ws.svg.vec', 2880, 1440),
  'XK': LocalFlagAsset.vector('assets/images/flags/xk.svg.vec', 840, 600),
  'YE': LocalFlagAsset.vector('assets/images/flags/ye.svg.vec', 9, 6),
  'YT': LocalFlagAsset.vector('assets/images/flags/yt.svg.vec', 3, 2),
  'ZA': LocalFlagAsset.vector('assets/images/flags/za.svg.vec', 9, 6),
  'ZM': LocalFlagAsset.vector('assets/images/flags/zm.svg.vec', 2100, 1400),
  'ZW': LocalFlagAsset.vector('assets/images/flags/zw.svg.vec', 1260, 630),
};

class LocalCountryFlag extends StatefulWidget {
  const LocalCountryFlag({
    super.key,
    required this.countryCode,
    required this.size,
    required this.fallback,
    this.placeholder,
    this.refreshing = false,
    this.signalState = CountryFlagSignalState.none,
  });

  final String? countryCode;
  final double size;
  final Widget fallback;
  final Widget? placeholder;
  final bool refreshing;
  final CountryFlagSignalState signalState;

  @override
  State<LocalCountryFlag> createState() => _LocalCountryFlagState();
}

class _LocalCountryFlagState extends State<LocalCountryFlag> {
  AssetBundle? _bundle;
  ImageConfiguration? _imageConfig;
  ImageStream? _imageStream;
  ImageStreamListener? _imageListener;
  _LoadedFlag? _loaded;
  _SignalCardFace? _stickySignalFace;
  String? _requestedPath;
  var _generation = 0;
  var _failed = false;
  var _syncing = false;

  String? get _normalizedCode {
    final code = widget.countryCode?.trim().toUpperCase();
    return code == 'UK' ? 'GB' : code;
  }

  LocalFlagAsset? get _targetAsset =>
      widget.signalState == CountryFlagSignalState.none
      ? localCountryFlags[_normalizedCode]
      : null;

  _SignalCardFace? get _activeSignalFace => switch (widget.signalState) {
    CountryFlagSignalState.probing => const _SignalCardFace(probing: true),
    CountryFlagSignalState.failed => const _SignalCardFace(probing: false),
    CountryFlagSignalState.none => null,
  };

  @override
  void initState() {
    super.initState();
    _stickySignalFace = _activeSignalFace;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bundle = DefaultAssetBundle.of(context);
    final config = createLocalImageConfiguration(context);
    final changed = _bundle != bundle || _imageConfig != config;
    _bundle = bundle;
    _imageConfig = config;
    if (changed) {
      _syncTarget(force: true);
    }
  }

  @override
  void didUpdateWidget(LocalCountryFlag oldWidget) {
    super.didUpdateWidget(oldWidget);
    final signal = _activeSignalFace;
    if (signal != null) {
      _stickySignalFace = signal;
    }
    if (oldWidget.countryCode != widget.countryCode ||
        oldWidget.signalState != widget.signalState) {
      _syncTarget();
    }
  }

  @override
  void dispose() {
    _generation++;
    _clearImageListener();
    final current = _loaded;
    _loaded = null;
    current?.dispose();
    super.dispose();
  }

  void _clearImageListener() {
    if (_imageStream != null && _imageListener != null) {
      _imageStream!.removeListener(_imageListener!);
    }
    _imageStream = null;
    _imageListener = null;
  }

  void _retireFlag(_LoadedFlag retired) {
    WidgetsBinding.instance.addPostFrameCallback((_) => retired.dispose());
  }

  void _syncTarget({bool force = false}) {
    final asset = _targetAsset;
    final code = widget.countryCode ?? '';
    if (asset == null) {
      _generation++;
      _clearImageListener();
      _requestedPath = null;
      final previous = _loaded;
      _loaded = null;
      _failed = false;
      if (widget.signalState == CountryFlagSignalState.none) {
        _stickySignalFace = null;
        if (previous != null) _retireFlag(previous);
      }
      return;
    }
    if (!force && _requestedPath == asset.path && !_failed) {
      return;
    }
    _requestedPath = asset.path;
    _failed = false;
    final gen = ++_generation;
    _clearImageListener();
    final bundle = _bundle;
    if (bundle == null) return;
    _syncing = true;
    try {
      if (asset.path.endsWith('.svg.vec')) {
        unawaited(_loadVector(bundle, code, asset, gen));
      } else {
        _loadRaster(bundle, code, asset, gen);
      }
    } finally {
      _syncing = false;
    }
  }

  Future<void> _loadVector(
    AssetBundle bundle,
    String code,
    LocalFlagAsset asset,
    int gen,
  ) async {
    try {
      final picture = await vg.loadPicture(
        AssetBytesLoader(asset.path, assetBundle: bundle),
        null,
      );
      if (!mounted || gen != _generation) {
        picture.picture.dispose();
        return;
      }
      setState(() {
        _stickySignalFace = null;
        _loaded = _LoadedFlag(code: code, asset: asset, picture: picture);
      });
    } catch (_) {
      if (!mounted || gen != _generation) return;
      setState(() {
        _stickySignalFace = null;
        _failed = true;
      });
    }
  }

  void _loadRaster(
    AssetBundle bundle,
    String code,
    LocalFlagAsset asset,
    int gen,
  ) {
    final provider = AssetImage(asset.path, bundle: bundle);
    final stream = provider.resolve(_imageConfig ?? ImageConfiguration.empty);
    final listener = ImageStreamListener(
      (imageInfo, synchronousCall) {
        if (!mounted || gen != _generation) {
          imageInfo.dispose();
          return;
        }
        _clearImageListener();
        final next = _LoadedFlag(code: code, asset: asset, image: imageInfo);
        if (synchronousCall && _syncing) {
          _stickySignalFace = null;
          _loaded = next;
        } else {
          setState(() {
            _stickySignalFace = null;
            _loaded = next;
          });
        }
      },
      onError: (_, _) {
        if (!mounted || gen != _generation) return;
        _clearImageListener();
        if (_syncing) {
          _stickySignalFace = null;
          _failed = true;
        } else {
          setState(() {
            _stickySignalFace = null;
            _failed = true;
          });
        }
      },
    );
    _imageStream = stream;
    _imageListener = listener;
    stream.addListener(listener);
  }

  @override
  Widget build(BuildContext context) {
    final signalFace = _activeSignalFace;
    final _FlagStageFace? stageFace;
    if (signalFace != null) {
      stageFace = signalFace;
    } else if (_targetAsset == null) {
      return widget.fallback;
    } else if (_loaded case final loaded?) {
      stageFace = loaded;
    } else if (_failed) {
      return widget.fallback;
    } else if (_stickySignalFace case final held?) {
      stageFace = held;
    } else {
      return widget.placeholder ?? widget.fallback;
    }
    return OutboundInfoReveal(
      identity: 'flag-mounted',
      child: _FlagMagneticStage(
        current: stageFace,
        size: widget.size,
        refreshing:
            widget.refreshing ||
            (stageFace is _SignalCardFace && stageFace.probing),
        onRetire: _retireFlag,
      ),
    );
  }
}

class LocalCountryFlagPlaceholder extends StatelessWidget {
  const LocalCountryFlagPlaceholder({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: size,
      child: Center(
        child: SizedBox(
          width: size,
          height: size * _flagHeightFraction,
          child: ClipRSuperellipse(
            borderRadius: AppRadius.all(_flagCorner),
            child: _PlaceholderPulse(
              child: ColoredBox(
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.10),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
