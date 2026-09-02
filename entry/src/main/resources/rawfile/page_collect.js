(function () {
  const mode = '__MODE__';
  const protocolVersion = Number('__PROTOCOL_VERSION__');
  const sessionId = '__SESSION__';
  const allowNavigation = '__ALLOW_NAV__' === 'true';
  const localDateKey = (value) => String(value.getFullYear()) + '-' +
    String(value.getMonth() + 1).padStart(2, '0') + '-' + String(value.getDate()).padStart(2, '0');
  const result = (phase, extra) => JSON.stringify(Object.assign({
    version: protocolVersion, sessionId, mode, target: mode, phase,
    recoverable: true, authState: 'verifying'
  }, extra || {}));
  const text = (node) => String(node && (node.textContent || node.innerText) || '').trim();
  const parseWeeks = (raw) => {
    const values = [];
    String(raw || '').replace(/第/g, '').replace(/周/g, '').replace(/（/g, '(').replace(/）/g, ')')
      .replace(/~/g, '-').split(/[,，、;]/).forEach((rawPart) => {
        const part = rawPart.trim(); const odd = /\(单\)|单/.test(part); const even = /\(双\)|双/.test(part);
        const match = part.replace(/\s|\((?:单|双)\)|单|双/g, '').match(/(\d+)(?:-(\d+))?/);
        if (!match) return;
        const start = Number(match[1]); const end = Number(match[2] || match[1]);
        for (let week = start; week <= end && week <= 53; week++) {
          if (week < 1 || odd && week % 2 === 0 || even && week % 2 !== 0) continue;
          if (!values.includes(week)) values.push(week);
        }
      });
    return values.sort((left, right) => left - right);
  };
  const pageText = text(document.body);
  if (location.hostname === 'uis.nwpu.edu.cn') {
    if (/验证码错误|验证码已失效|短信验证码错误/.test(pageText)) {
      return result('sms_error', { authState: 'risk_controlled', recoverable: false, message: '验证码错误或已失效' });
    }
    const sms = document.querySelector('input[name*=sms i],input[id*=sms i],input[placeholder*=验证码]');
    if (sms) return result('sms_required', { authState: 'risk_controlled', recoverable: false,
      message: '需要在前台完成短信验证码' });
    if (/用户名或密码错误|账号或密码错误|密码错误/.test(pageText)) {
      return result('credentials_error', { authState: 'interactive_required', recoverable: false,
        message: '账号或密码错误' });
    }
    const username = document.querySelector('#username,input[name=username],input[name=account]');
    const password = document.querySelector('#password,input[name=password],input[type=password]');
    if (username || password) return result('credentials_required', { authState: 'interactive_required',
      recoverable: false, message: '请完成校方统一身份认证' });
    return result('interactive_login', { authState: 'interactive_required', recoverable: false,
      message: '请在统一认证页面继续操作' });
  }
  if (location.hostname === 'jwxt.nwpu.edu.cn') {
    if (location.pathname.includes('/student/sso-login')) {
      const key = '__aoxiangAssistantSsoArrivedAt_' + sessionId;
      const arrivedAt = Number(sessionStorage.getItem(key) || Date.now());
      sessionStorage.setItem(key, String(arrivedAt));
      if (Date.now() - arrivedAt < 20000) {
        return result('credentials_pending', { authState: 'verifying', recoverable: true,
          message: '账号已提交，正在等待校方跳转' });
      }
      return result('interactive_login', { authState: 'interactive_required', recoverable: false,
        message: '校方登录跳转超时，请返回认证页检查提示' });
    }
    if (mode === 'bootstrap' || mode === 'validate') {
      const protectedPage = location.pathname.startsWith('/student/') &&
        !location.pathname.includes('/sso-login');
      return protectedPage ? result('credentials_valid', { authState: 'authenticated', recoverable: false,
        sessionContext: { verifiedAt: Date.now(), successfulSemesterIds: [], failedSemesterIds: [] } }) :
        result('waiting', { message: '正在确认教务会话' });
    }
    if (mode === 'grades' && location.pathname.includes('/for-std/student-portrait')) {
      const stored = sessionStorage.getItem('__aoxiangAssistantGradePayload_' + sessionId);
      if (!stored) return result('target_error', { message: 'GPA 回退缺少成绩会话' });
      let payload;
      try { payload = JSON.parse(stored); } catch (_) {
        return result('target_error', { message: 'GPA 回退成绩会话无效' });
      }
      const candidates = [];
      document.querySelectorAll('.myScore .score-item,.myScore .score-info,.score-content > li,body *')
        .forEach((node) => {
          const value = text(node);
          if (value.length > 0 && value.length < 180 && /GPA|平均(?:学分)?绩点|cumulative[_ ]?gpa|average[_ ]?gpa/i.test(value)) {
            candidates.push(value);
          }
        });
      let gpa = null;
      for (const value of candidates) {
        const match = value.match(/(?:GPA|平均(?:学分)?绩点)\s*[：:]?\s*(\d(?:\.\d{1,4})?)/i) ||
          value.match(/(\d(?:\.\d{1,4})?)\s*个人\s*GPA/i);
        if (match) {
          const parsed = Number(match[1]);
          if (Number.isFinite(parsed) && parsed >= 0 && parsed <= 5) { gpa = parsed; break; }
        }
      }
      if (gpa !== null) payload.gpaResponse = { gpa };
      const started = Number(sessionStorage.getItem('__aoxiangAssistantPortraitStarted_' + sessionId) || 0);
      if (gpa !== null || started > 0 && Date.now() - started >= 12000) {
        sessionStorage.removeItem('__aoxiangAssistantGradePayload_' + sessionId);
        sessionStorage.removeItem('__aoxiangAssistantPortraitStarted_' + sessionId);
        return result('data', { authState: 'authenticated', response: payload,
          sessionContext: payload.sessionContext });
      }
      return result('portrait_page', { message: '正在读取学生画像 GPA' });
    }
    if (mode === 'grades') {
      if (!location.pathname.includes('/student/for-std/grade/sheet')) {
        if (allowNavigation) { setTimeout(() => location.replace('/student/for-std/grade/sheet/'), 50);
          return result('clicked', { message: '正在打开成绩页面' }); }
        return result('waiting', { message: '正在等待成绩页面' });
      }
      const rows = [];
      document.querySelectorAll('table tbody tr').forEach((row) => {
        const cells = Array.from(row.querySelectorAll('td')).map(text);
        if (cells.length < 3) return;
        const name = cells.find((value) => value.length > 1 && !/^[-+]?\d+(\.\d+)?$/.test(value));
        const nameIndex = cells.indexOf(name);
        const numbers = cells.slice(Math.max(0, nameIndex + 1))
          .map((value) => Number(value.replace(/[^0-9.\-]/g, ''))).filter(Number.isFinite);
        if (!name || numbers.length === 0) return;
        // Grade tables commonly expose credits before score and point. Keep a
        // positive 0–8 value as a best-effort credit fallback so a successful
        // page collection still contributes to the weighted average.
        const credits = numbers[0] !== undefined && numbers[0] > 0 && numbers[0] <= 8 ? numbers[0] :
          numbers.find((value) => value > 0 && value <= 8) || 0;
        const point = numbers[1] !== undefined && numbers[1] >= 0 && numbers[1] <= 5 ? numbers[1] :
          numbers.find((value) => value >= 0 && value <= 5 && value !== credits);
        const score = numbers[2] !== undefined && numbers[2] >= 0 && numbers[2] <= 100 ? numbers[2] :
          numbers.find((value) => value >= 50 && value <= 100) ||
          numbers.find((value) => value >= 0 && value <= 100);
        rows.push({ published: true, course: { nameZh: name, credits }, gaGrade: score, gp: point });
      });
      if (rows.length > 0) return result('data', { authState: 'authenticated',
        response: { gradeResponses: [{ semesterId2studentGrades: { 'page-fallback': rows } }],
          successfulSemesterIds: ['page-fallback'], failedSemesterIds: [] },
        sessionContext: { currentSemesterId: 'page-fallback', successfulSemesterIds: ['page-fallback'],
          failedSemesterIds: [], verifiedAt: Date.now() } });
      return result('target_error', { message: '成绩接口与页面采集均未返回数据' });
    }
    if (mode === 'schedule') {
      if (!location.pathname.includes('/student/for-std/course-table')) {
        if (allowNavigation) { setTimeout(() => location.replace('/student/for-std/course-table'), 50);
          return result('clicked', { message: '正在打开课表页面' }); }
        return result('waiting', { message: '正在等待课表页面' });
      }
      const activities = [];
      document.querySelectorAll('[data-course-name],.course-item,.activity').forEach((node, index) => {
        const data = node.dataset || {};
        const name = String(data.courseName || text(node.querySelector('.course-name')) ||
          node.getAttribute('title') || '').trim();
        if (!name) return;
        activities.push({ courseId: data.courseId || 'fallback-' + index, courseName: name,
          courseCode: data.courseCode || '', weekday: Number(data.weekday || 1),
          startUnit: Number(data.startUnit || 1), endUnit: Number(data.endUnit || data.startUnit || 1),
          weekIndexes: parseWeeks(data.weeks || '1'),
          room: String(data.location || data.room || ''), teachers: [] });
      });
      if (activities.length > 0) {
        const today = new Date(); const start = new Date(today.getFullYear(), today.getMonth(), today.getDate());
        start.setDate(start.getDate() - (start.getDay() === 0 ? 6 : start.getDay() - 1));
        const end = new Date(start); end.setDate(end.getDate() + 139);
        return result('schedule_data', { authState: 'authenticated', response: {
          semester: { id: 'page-fallback', name: '页面采集学期', startDate: localDateKey(start),
            endDate: localDateKey(end) }, printData: { studentTableVm: { activities } } },
          sessionContext: { currentSemesterId: 'page-fallback', successfulSemesterIds: ['page-fallback'],
            failedSemesterIds: [], verifiedAt: Date.now() } });
      }
      return result('target_error', { message: '课表接口与页面采集均未返回数据' });
    }
  }
  if (location.hostname === 'yktapp.nwpu.edu.cn' && mode === 'electricity') {
    if (location.pathname.startsWith('/plat')) {
      const token = new URL(location.href).searchParams.get('synjones-auth') ||
        sessionStorage.getItem('access_token') || '';
      if (token && allowNavigation) {
        const target = location.origin + '/jfdt/charge/feeitem/toAppitem?feeitemid=182&synjones-auth=' +
          encodeURIComponent(token) + '&appId=36&loginFrom=h5&type=app';
        setTimeout(() => location.replace(target), 50);
        return result('clicked', { message: '正在打开电费页面' });
      }
      return result('waiting', { message: '正在等待一卡通会话' });
    }
    const parseElectricityValue = (value) => {
      const match = String(value == null ? '' : value).match(/-?\d+(?:\.\d+)?/);
      const parsed = match ? Number.parseFloat(match[0]) : Number.NaN;
      return Number.isFinite(parsed) && parsed >= 0 && parsed < 100000 ? parsed : null;
    };
    const electricityLabels = [
      '剩余电费', '电费余额', '剩余金额', '当前剩余电量', '剩余电量', '电量余额'
    ];
    const valueFromInfo = (info) => {
      if (!info || typeof info !== 'object') return null;
      for (const label of electricityLabels) {
        if (!Object.prototype.hasOwnProperty.call(info, label)) continue;
        const parsed = parseElectricityValue(info[label]);
        if (parsed !== null) return parsed;
      }
      for (const [label, value] of Object.entries(info)) {
        if (!/(?:剩余.*(?:电费|金额|电量)|(?:电费|电量).*余额)/.test(String(label))) continue;
        const parsed = parseElectricityValue(value);
        if (parsed !== null) return parsed;
      }
      return null;
    };
    const roots = []; const app = document.querySelector('#app'); if (app && app.__vue__) roots.push(app.__vue__);
    const visited = new Set();
    while (roots.length && visited.size < 100) {
      const component = roots.shift(); if (!component || visited.has(component)) continue; visited.add(component);
      const data = component.$data || {};
      const candidates = [component.aboutEleric && component.aboutEleric.electricInfo,
        data.aboutEleric && data.aboutEleric.electricInfo, component.electricInfo, data.electricInfo];
      for (const candidate of candidates) {
        const showData = candidate && candidate.map && candidate.map.showData || candidate;
        const balance = valueFromInfo(showData);
        if (balance !== null) return result('electricity_data', {
          authState: 'authenticated', response: { balance }, sessionContext: { verifiedAt: Date.now(),
            successfulSemesterIds: [], failedSemesterIds: [] } });
      }
      if (component.$children) component.$children.forEach((child) => roots.push(child));
    }
    const compact = pageText.replace(/\s+/g, ' ');
    const match = compact.match(/(?:当前剩余电量|剩余电量|电量余额|剩余电费|电费余额|剩余金额)[^\d-]{0,32}(-?\d+(?:\.\d+)?)/) ||
      compact.match(/(?:剩余电费|电费余额|剩余金额)\s*[：:]?\s*(?:¥|￥)?\s*(-?\d+(?:\.\d+)?)\s*元/) ||
      compact.match(/(?:¥|￥)?\s*(-?\d+(?:\.\d+)?)\s*(?:元|度)\s*[：:]?\s*(?:剩余电费|电费余额|剩余金额|当前剩余电量|剩余电量|电量余额)/);
    if (match) {
      const balance = Number(match[1]);
      if (Number.isFinite(balance) && balance >= 0 && balance < 100000) {
        return result('electricity_data', { authState: 'authenticated', response: { balance },
          sessionContext: { verifiedAt: Date.now(), successfulSemesterIds: [], failedSemesterIds: [] } });
      }
    }
    return result('waiting', { message: '正在读取一卡通电费数据' });
  }
  return result('api_unavailable', { message: '当前页面不支持采集' });
})();
