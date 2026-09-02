(function () {
  const mode = '__MODE__';
  const protocolVersion = Number('__PROTOCOL_VERSION__');
  const sessionId = '__SESSION__';
  const allowNavigation = '__ALLOW_NAV__' === 'true';
  const localDateKey = (value) => String(value.getFullYear()) + '-' +
    String(value.getMonth() + 1).padStart(2, '0') + '-' + String(value.getDate()).padStart(2, '0');
  const stateKey = '__aoxiangAssistantApiState_' + mode + '_' + sessionId;
  if (window[stateKey]) return JSON.stringify(window[stateKey]);
  const envelope = (phase) => ({
    version: protocolVersion, sessionId, mode, target: mode, phase,
    recoverable: true, authState: 'verifying'
  });
  const state = envelope('api_waiting');
  window[stateKey] = state;
  const request = async (url, kind) => {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 12000);
    try {
      const response = await fetch(url, {
        credentials: 'include', cache: 'no-store', redirect: 'follow', signal: controller.signal,
        headers: { Accept: kind === 'text' ? 'text/html,*/*' : 'application/json' }
      });
      const finalUrl = String(response.url || '');
      if (finalUrl.includes('uis.nwpu.edu.cn') || /\/sso-login(?:[/?#]|$)/.test(finalUrl)) {
        const error = new Error('登录会话已失效'); error.status = 401; throw error;
      }
      if (!response.ok) {
        const error = new Error('HTTP ' + response.status); error.status = response.status; throw error;
      }
      const text = await response.text();
      if (/uis\.nwpu\.edu\.cn|统一身份认证|name=["']password["']/i.test(text)) {
        const error = new Error('登录会话已失效'); error.status = 401; throw error;
      }
      return kind === 'text' ? text : JSON.parse(text);
    } finally { clearTimeout(timer); }
  };
  const decodeJavascriptString = (value) => JSON.parse('"' + String(value || '').replace(/\\'/g, "'") + '"');
  const extractSemesters = (html) => {
    const match = String(html || '').match(/(?:var|const|let)\s+semesters\s*=\s*JSON\.parse\(\s*'([\s\S]*?)'\s*\)/);
    if (!match) throw new Error('semester data unavailable');
    const values = JSON.parse(decodeJavascriptString(match[1]));
    if (!Array.isArray(values) || values.length === 0) throw new Error('semester data unavailable');
    return values;
  };
  const extractStudentId = (html) => {
    const source = String(html || '');
    const hidden = source.match(/id=["']studentId["'][^>]*value=["']([^"']+)["']/i) ||
      source.match(/value=["']([^"']+)["'][^>]*id=["']studentId["']/i);
    if (hidden && hidden[1]) return hidden[1];
    const variable = source.match(/(?:var|const|let)\s+studentId\s*=\s*["']?([^;"'\s]+)["']?\s*;/);
    return variable && variable[1] ? variable[1] : '';
  };
  const studentIdFromScheduleResources = () => {
    try {
      const entries = performance.getEntriesByType('resource').slice().reverse();
      for (const entry of entries) {
        const match = String(entry && entry.name || '').match(
          /\/for-std\/course-table\/semester\/[^/]+\/print-data\/([^/?#]+)/);
        if (match && match[1]) return decodeURIComponent(match[1]);
      }
    } catch (_) {}
    return '';
  };
  const studentIdFromPage = () => {
    const input = document.querySelector('#studentId');
    return String(window.studentId || input && input.value || '');
  };
  const waitForScheduleStudentId = () => new Promise((resolve) => {
    const deadline = Date.now() + 4000;
    const check = () => {
      const value = studentIdFromScheduleResources() || studentIdFromPage();
      if (value || Date.now() >= deadline) resolve(value); else setTimeout(check, 200);
    };
    check();
  });
  const fetchStudentId = async () => {
    const response = await request('/student/for-std/student-portrait/getStdInfo', 'json');
    return String(response && response.student && response.student.id || '');
  };
  const dateValue = (value) => /^\d{4}-\d{2}-\d{2}$/.test(String(value || '')) ? String(value) : '';
  const chooseSemester = (values, today) => {
    const sorted = values.slice().filter((value) => value && dateValue(value.startDate))
      .sort((left, right) => dateValue(left.startDate).localeCompare(dateValue(right.startDate)));
    if (sorted.length === 0) throw new Error('semester data unavailable');
    const containing = sorted.find((value) => {
      const start = dateValue(value.startDate); const end = dateValue(value.endDate);
      return start <= today && (!end || today <= end);
    });
    if (containing) return { sorted, index: sorted.indexOf(containing) };
    const nextIndex = sorted.findIndex((value) => dateValue(value.startDate) > today);
    return { sorted, index: nextIndex >= 0 ? nextIndex : sorted.length - 1 };
  };
  const containsGpa = (value) => {
    if (!value || typeof value !== 'object') return false;
    try {
      return /"(?:[A-Za-z][A-Za-z0-9_-]*gpa[A-Za-z0-9_-]*|gpa|avgGpa|avg_gpa|averageGpa|average_gpa|studentGpa|student_gpa|cumulativeGpa|cumulative_gpa|gradePointAverage|grade_point_average|averageGradePoint|average_grade_point|平均绩点|平均学分绩点|累计平均学分绩点)"\s*:/i
        .test(JSON.stringify(value));
    } catch (_) { return false; }
  };
  const containsGradeRows = (payload) => Array.isArray(payload && payload.gradeResponses) &&
    payload.gradeResponses.some((response) => {
      const groups = response && response.semesterId2studentGrades;
      return groups && typeof groups === 'object' && Object.values(groups)
        .some((rows) => Array.isArray(rows) && rows.length > 0);
    });
  const lastActivityDate = (semester, printData) => {
    const startDate = dateValue(semester && semester.startDate); if (!startDate) return '';
    const activities = printData && printData.studentTableVm && Array.isArray(printData.studentTableVm.activities) ?
      printData.studentTableVm.activities : [];
    const start = new Date(startDate + 'T00:00:00Z');
    const day = start.getUTCDay(); start.setUTCDate(start.getUTCDate() - (day === 0 ? 6 : day - 1));
    let lastOffset = 13;
    activities.forEach((activity) => {
      const weekday = Number(activity && activity.weekday);
      if (weekday < 1 || weekday > 7) return;
      (Array.isArray(activity.weekIndexes) ? activity.weekIndexes : []).forEach((raw) => {
        const week = Number(raw); if (Number.isFinite(week) && week > 0) {
          lastOffset = Math.max(lastOffset, (week - 1) * 7 + weekday - 1);
        }
      });
    });
    start.setUTCDate(start.getUTCDate() + lastOffset); return start.toISOString().slice(0, 10);
  };
  const collectGrades = async () => {
    const html = await request('/student/for-std/grade/sheet/', 'text');
    const studentId = extractStudentId(html) || await fetchStudentId();
    if (!studentId) throw new Error('studentId missing');
    const semesters = extractSemesters(html);
    const successfulSemesterIds = []; const failedSemesterIds = []; const gradeResponses = [];
    for (let index = 0; index < semesters.length; index += 4) {
      const batch = semesters.slice(index, index + 4);
      const values = await Promise.all(batch.map(async (semester) => {
        try {
          const response = await request('/student/for-std/grade/sheet/info/' + encodeURIComponent(studentId) +
            '?semester=' + encodeURIComponent(semester.id), 'json');
          return { id: String(semester.id), response };
        } catch (_) { return { id: String(semester.id), response: null }; }
      }));
      values.forEach((value) => {
        if (value.response === null) failedSemesterIds.push(value.id);
        else { successfulSemesterIds.push(value.id); gradeResponses.push(value.response); }
      });
    }
    if (successfulSemesterIds.length === 0) throw new Error('No grade response');
    const gpaResponse = await request('/student/for-std/student-portrait/getMyGpa?studentAssoc=' +
      encodeURIComponent(studentId), 'json').catch(() => null);
    const choice = chooseSemester(semesters, localDateKey(new Date()));
    return { gradeResponses, gpaResponse: containsGpa(gpaResponse) ? gpaResponse : null,
      successfulSemesterIds, failedSemesterIds,
      sessionContext: { studentId, currentSemesterId: String(choice.sorted[choice.index].id),
        successfulSemesterIds, failedSemesterIds, verifiedAt: Date.now() } };
  };
  const collectSchedule = async () => {
    const html = await request('/student/for-std/course-table', 'text');
    const studentId = extractStudentId(html) || await waitForScheduleStudentId() || await fetchStudentId();
    if (!studentId) throw new Error('studentId missing');
    const today = localDateKey(new Date());
    const choice = chooseSemester(extractSemesters(html), today);
    let index = choice.index; let semester; let printData;
    while (true) {
      semester = choice.sorted[index];
      semester = await request('/student/ws/semester/get/' + encodeURIComponent(semester.id), 'json')
        .catch(() => semester);
      printData = await request('/student/for-std/course-table/semester/' + encodeURIComponent(semester.id) +
        '/print-data/' + encodeURIComponent(studentId), 'json');
      const effectiveEnd = lastActivityDate(semester, printData);
      if (!effectiveEnd || today <= effectiveEnd || index >= choice.sorted.length - 1) break;
      index++;
    }
    const currentSemesterId = String(semester.id || choice.sorted[index].id);
    return { semester, printData, sessionContext: { studentId, currentSemesterId,
      successfulSemesterIds: [currentSemesterId], failedSemesterIds: [], verifiedAt: Date.now() } };
  };
  const collectElectricity = () => {
    const roots = []; const app = document.querySelector('#app'); if (app && app.__vue__) roots.push(app.__vue__);
    const visited = new Set();
    while (roots.length) {
      const component = roots.shift(); if (!component || visited.has(component)) continue; visited.add(component);
      const value = component.aboutEleric && component.aboutEleric.electricInfo ||
        component.$data && component.$data.aboutEleric && component.$data.aboutEleric.electricInfo ||
        component.electricInfo || component.$data && component.$data.electricInfo;
      if (value && value.map && value.map.showData) return value;
      if (value && typeof value === 'object' && Object.keys(value).some((key) =>
        /剩余.*(?:电费|金额|电量)|(?:电费|电量).*余额/.test(key))) {
        return { map: { showData: value } };
      }
      if (component.$children) component.$children.forEach((child) => roots.push(child));
    }
    // Vue 3 pages may not expose __vue__ on #app. Keep the same DOM fallback
    // as the upstream collector so a rendered balance is still usable.
    const labels = /(?:剩余电费|电费余额|剩余金额|当前剩余电量|剩余电量|电量余额)/;
    const nodes = Array.from(document.querySelectorAll('body *'));
    for (let i = 0; i < nodes.length; i++) {
      const value = String(nodes[i].innerText || nodes[i].textContent || '').replace(/\s+/g, ' ').trim();
      if (value.length === 0 || value.length > 240 || !labels.test(value)) continue;
      const direct = value.match(/(?:当前剩余电量|剩余电量|电量余额|剩余电费|电费余额|剩余金额)[^\d-]{0,32}(-?\d+(?:\.\d+)?)/) ||
        value.match(/(-?\d+(?:\.\d+)?)[^\d]{0,16}(?:元|度)?[^\d]{0,16}(?:剩余电费|电费余额|剩余金额|当前剩余电量|剩余电量|电量余额)/);
      if (direct) {
        const balance = Number(direct[1]);
        if (Number.isFinite(balance) && balance >= 0 && balance < 100000) return { balance };
      }
    }
    throw new Error('electricity data missing');
  };
  if ((mode === 'grades' || mode === 'schedule') && location.hostname === 'jwxt.nwpu.edu.cn') {
    if (location.pathname.includes('/student/sso-login')) {
      state.phase = 'api_unavailable'; state.message = '正在等待统一认证跳转';
      return JSON.stringify(state);
    }
    if (mode === 'grades' && location.pathname.includes('/for-std/student-portrait') &&
      sessionStorage.getItem('__aoxiangAssistantGradePayload_' + sessionId)) {
      state.phase = 'api_unavailable'; state.message = '正在从学生画像回退读取 GPA';
      return JSON.stringify(state);
    }
    const path = mode === 'grades' ? '/student/for-std/grade/sheet/' : '/student/for-std/course-table';
    if (!location.pathname.includes(path.replace(/\/$/, ''))) {
      if (allowNavigation) {
        state.phase = 'clicked'; state.message = mode === 'grades' ? '正在打开成绩页面' : '正在打开课表页面';
        setTimeout(() => location.replace(location.origin + path), 50);
      }
      return JSON.stringify(state);
    }
  } else if (mode !== 'electricity' || location.hostname !== 'yktapp.nwpu.edu.cn') {
    state.phase = 'api_unavailable'; return JSON.stringify(state);
  }
  if (mode === 'electricity' && location.pathname.startsWith('/plat')) {
    const token = new URL(location.href).searchParams.get('synjones-auth') ||
      sessionStorage.getItem('access_token') || '';
    if (token && allowNavigation) {
      state.phase = 'clicked'; state.message = '正在打开电费页面';
      const target = location.origin + '/jfdt/charge/feeitem/toAppitem?feeitemid=182&synjones-auth=' +
        encodeURIComponent(token) + '&appId=36&loginFrom=h5&type=app';
      setTimeout(() => location.replace(target), 50);
    } else {
      state.phase = 'api_unavailable'; state.message = '正在等待一卡通会话';
    }
    return JSON.stringify(state);
  }
  if (mode === 'electricity' && !location.pathname.startsWith('/jfdt/')) {
    state.phase = 'api_unavailable'; state.message = '当前页面尚未进入电费查询';
    return JSON.stringify(state);
  }
  (async () => {
    try {
      const response = mode === 'grades' ? await collectGrades() : mode === 'schedule' ? await collectSchedule() :
        collectElectricity();
      if (mode === 'grades' && !containsGradeRows(response)) {
        throw new Error('grade data missing');
      }
      if (mode === 'grades' && response.gpaResponse === null) {
        sessionStorage.setItem('__aoxiangAssistantGradePayload_' + sessionId, JSON.stringify(response));
        sessionStorage.setItem('__aoxiangAssistantPortraitStarted_' + sessionId, String(Date.now()));
        state.phase = 'portrait_page'; state.message = 'GPA 接口为空，正在打开学生画像';
        if (allowNavigation) setTimeout(() => location.replace(
          location.origin + '/student/for-std/student-portrait'), 50);
        return;
      }
      state.phase = mode === 'grades' ? 'grade_api_raw' : mode === 'schedule' ? 'schedule_api_raw' :
        'electricity_api_raw';
      state.response = response;
      state.sessionContext = response.sessionContext || { studentId: '', currentSemesterId: '',
        successfulSemesterIds: [], failedSemesterIds: [], verifiedAt: Date.now() };
      state.authState = 'authenticated';
    } catch (error) {
      state.phase = 'target_error'; state.message = String(error && error.message || error);
      const status = Number(error && error.status || 0);
      if (status === 401 || /登录|login|认证|unauthorized/i.test(state.message)) {
        state.authState = 'interactive_required'; state.recoverable = false;
      } else if (status === 412 || /验证码|captcha|风控|risk/i.test(state.message)) {
        state.authState = 'risk_controlled'; state.recoverable = false;
      }
    }
  })();
  return JSON.stringify(state);
})();
