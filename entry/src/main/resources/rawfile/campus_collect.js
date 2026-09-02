(function () {
  const mode = '__MODE__';
  const protocolVersion = Number('__PROTOCOL_VERSION__');
  const session = '__SESSION__';
  const localDateKey = (value) => String(value.getFullYear()) + '-' +
    String(value.getMonth() + 1).padStart(2, '0') + '-' + String(value.getDate()).padStart(2, '0');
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
  const stateKey = '__aoxiangAssistantApiState_' + mode + '_' + session;
  if (window[stateKey]) {
    return JSON.stringify(window[stateKey]);
  }
  const state = {
    version: protocolVersion,
    phase: 'api_waiting',
    target: mode,
    recoverable: true,
    authState: 'authenticated'
  };
  window[stateKey] = state;
  const request = async (url, kind) => {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 12000);
    try {
      const response = await fetch(url, {
        credentials: 'include', cache: 'no-store', signal: controller.signal,
        headers: { Accept: kind === 'text' ? 'text/html,*/*' : 'application/json' }
      });
      if (!response.ok) {
        const failure = new Error('HTTP ' + response.status);
        failure.status = response.status;
        throw failure;
      }
      return kind === 'text' ? response.text() : response.json();
    } finally {
      clearTimeout(timer);
    }
  };
  const decodeJavascriptString = (value) => {
    const normalized = String(value || '').replace(/\\'/g, "'");
    return JSON.parse('"' + normalized + '"');
  };
  const extractSemesters = (html) => {
    const match = String(html || '').match(
      /(?:var|const|let)\s+semesters\s*=\s*JSON\.parse\(\s*'([\s\S]*?)'\s*\)/);
    if (!match) throw new Error('semester data unavailable');
    const semesters = JSON.parse(decodeJavascriptString(match[1]));
    if (!Array.isArray(semesters) || semesters.length === 0) {
      throw new Error('semester data unavailable');
    }
    return semesters;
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
  const studentIdFromCurrentPage = () => {
    const input = document.querySelector('#studentId');
    return String(window.studentId || input && input.value || '');
  };
  const waitForScheduleStudentId = () => new Promise((resolve) => {
    const deadline = Date.now() + 4000;
    const check = () => {
      const value = studentIdFromScheduleResources() || studentIdFromCurrentPage();
      if (value || Date.now() >= deadline) resolve(value);
      else setTimeout(check, 200);
    };
    check();
  });
  const fetchStudentId = async () => {
    const response = await request('/student/for-std/student-portrait/getStdInfo', 'json');
    return String(response && response.student && response.student.id || '');
  };
  const isAuthFailure = (error) => {
    const status = Number(error && error.status || 0);
    const message = String(error && error.message || error);
    return status === 401 || status === 412 || /登录|login|认证|验证码|captcha|风控|risk/i.test(message);
  };
  const collectGradesApi = async () => {
    const html = await request('/student/for-std/grade/sheet/', 'text');
    const id = extractStudentId(html) || await fetchStudentId();
    if (!id) throw new Error('studentId missing');
    const semesters = extractSemesters(html);
    const gradeResponses = [];
    for (let i = 0; i < semesters.length; i += 4) {
      const batch = semesters.slice(i, i + 4);
      const values = await Promise.all(batch.map((semester) => request(
        '/student/for-std/grade/sheet/info/' + encodeURIComponent(id) + '?semester=' +
        encodeURIComponent(semester.id), 'json').catch(() => null)));
      values.filter(Boolean).forEach((value) => gradeResponses.push(value));
    }
    const gpaResponse = await request('/student/for-std/student-portrait/getMyGpa?studentAssoc=' +
      encodeURIComponent(id), 'json').catch(() => null);
    return { gradeResponses, gpaResponse };
  };
  const collectGradesFromPage = () => {
    const rows = Array.from(document.querySelectorAll('table tbody tr'));
    const grades = [];
    rows.forEach((row) => {
      const cells = Array.from(row.querySelectorAll('td')).map((cell) => String(cell.textContent || '').trim());
      if (cells.length < 3) return;
      const name = cells.find((value) => value.length > 1 && !/^[-+]?\d+(\.\d+)?$/.test(value));
      const numbers = cells.map((value) => Number(value.replace(/[^0-9.\-]/g, ''))).filter(Number.isFinite);
      if (!name || numbers.length === 0) return;
      const score = numbers.find((value) => value >= 0 && value <= 100);
      const point = numbers.find((value) => value >= 0 && value <= 5);
      grades.push({ published: true, course: { nameZh: name, credits: 0 }, gaGrade: score, gp: point });
    });
    if (grades.length === 0) throw new Error('grade page fallback unavailable');
    return { gradeResponses: [{ semesterId2studentGrades: { 'page-fallback': grades } }], gpaResponse: null };
  };
  const collectGrades = async () => {
    try { return await collectGradesApi(); }
    catch (error) {
      if (isAuthFailure(error) || !location.pathname.includes('/student/for-std/grade/sheet')) throw error;
      try { return collectGradesFromPage(); } catch (_) { throw error; }
    }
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
  const lastActivityDate = (semester, printData) => {
    const startDate = dateValue(semester && semester.startDate);
    if (!startDate) return '';
    const table = printData && printData.studentTableVm;
    const activities = table && Array.isArray(table.activities) ? table.activities : [];
    const start = new Date(startDate + 'T00:00:00Z');
    let lastOffset = 13;
    activities.forEach((activity) => {
      const weekday = Number.parseInt(activity && activity.weekday, 10);
      if (weekday < 1 || weekday > 7) return;
      (Array.isArray(activity.weekIndexes) ? activity.weekIndexes : []).forEach((value) => {
        const week = Number.parseInt(value, 10);
        if (Number.isFinite(week) && week > 0) lastOffset = Math.max(lastOffset, (week - 1) * 7 + weekday - 1);
      });
    });
    start.setUTCDate(start.getUTCDate() + lastOffset);
    return start.toISOString().slice(0, 10);
  };
  const collectScheduleApi = async () => {
    const html = await request('/student/for-std/course-table', 'text');
    const id = extractStudentId(html) || await waitForScheduleStudentId() || await fetchStudentId();
    if (!id) throw new Error('studentId missing');
    const today = localDateKey(new Date());
    const choice = chooseSemester(extractSemesters(html), today);
    let index = choice.index; let semester; let printData;
    while (true) {
      semester = choice.sorted[index];
      semester = await request('/student/ws/semester/get/' + encodeURIComponent(semester.id), 'json')
        .catch(() => semester);
      printData = await request('/student/for-std/course-table/semester/' +
        encodeURIComponent(semester.id) + '/print-data/' + encodeURIComponent(id), 'json');
      const effectiveEnd = lastActivityDate(semester, printData);
      if (!effectiveEnd || today <= effectiveEnd || index >= choice.sorted.length - 1) break;
      index++;
    }
    return { semester, printData };
  };
  const collectScheduleFromPage = () => {
    const nodes = Array.from(document.querySelectorAll('[data-course-name],.course-item,.activity'));
    const activities = [];
    nodes.forEach((node, index) => {
      const data = node.dataset || {};
      const name = String(data.courseName || node.querySelector('.course-name')?.textContent ||
        node.getAttribute('title') || '').trim();
      if (!name) return;
      const weeks = parseWeeks(data.weeks || '1');
      activities.push({ courseId: data.courseId || 'fallback-' + index, courseName: name,
        courseCode: data.courseCode || '', weekday: Number(data.weekday || 1),
        startUnit: Number(data.startUnit || 1), endUnit: Number(data.endUnit || data.startUnit || 1),
        weekIndexes: weeks, room: String(data.location || data.room || ''), teachers: [] });
    });
    if (activities.length === 0) throw new Error('schedule page fallback unavailable');
    const today = new Date();
    const start = new Date(today.getFullYear(), today.getMonth(), today.getDate());
    start.setDate(start.getDate() - (start.getDay() === 0 ? 6 : start.getDay() - 1));
    const end = new Date(start.getTime()); end.setDate(end.getDate() + 139);
    return { semester: { id: 'page-fallback', name: '页面采集学期',
      startDate: localDateKey(start), endDate: localDateKey(end) },
      printData: { studentTableVm: { activities } } };
  };
  const collectSchedule = async () => {
    try { return await collectScheduleApi(); }
    catch (error) {
      if (isAuthFailure(error) || !location.pathname.includes('/student/for-std/course-table')) throw error;
      try { return collectScheduleFromPage(); } catch (_) { throw error; }
    }
  };
  const collectElectricity = async () => {
    const roots = [];
    if (document.querySelector('#app')) roots.push(document.querySelector('#app').__vue__);
    const visited = new Set();
    while (roots.length) {
      const component = roots.shift();
      if (!component || visited.has(component)) continue;
      visited.add(component);
      const data = component.aboutEleric && component.aboutEleric.electricInfo ||
        component.$data && component.$data.aboutEleric && component.$data.aboutEleric.electricInfo ||
        component.electricInfo || component.$data && component.$data.electricInfo;
      if (data && data.map && Array.isArray(data.map.showData)) {
        for (const row of data.map.showData) {
          const label = String(row.name || row.title || row.label || '');
          if (/当前剩余电量|剩余电量|电费余额|剩余电费/.test(label)) {
            const value = Number(String(row.value || row.val || row.data || '').replace(/[^0-9.\-]/g, ''));
            if (Number.isFinite(value) && value >= 0 && value < 100000) return { balance: value };
          }
        }
      }
      if (component.$children) component.$children.forEach((child) => roots.push(child));
    }
    throw new Error('electricity data missing');
  };
  if ((mode === 'grades' || mode === 'schedule') && location.hostname === 'jwxt.nwpu.edu.cn') {
    const targetPath = mode === 'grades' ? '/student/for-std/grade/sheet/' : '/student/for-std/course-table';
    const onTarget = location.pathname.includes(targetPath.replace(/\/$/, ''));
    if (!onTarget) {
      state.phase = 'api_waiting';
      state.message = mode === 'grades' ? '正在打开成绩页面' : '正在打开课表页面';
      setTimeout(() => location.replace(location.origin + targetPath), 50);
      return JSON.stringify(state);
    }
  }
  (async () => {
    try {
      const response = mode === 'grades' ? await collectGrades() :
        mode === 'schedule' ? await collectSchedule() : await collectElectricity();
      state.phase = mode === 'grades' ? 'grade_api_raw' :
        mode === 'schedule' ? 'schedule_api_raw' : 'electricity_api_raw';
      state.response = response;
    } catch (error) {
      state.phase = 'target_error';
      state.message = String(error && error.message || error);
      const status = Number(error && error.status || 0);
      if (status === 401 || /登录|login|认证|unauthorized/i.test(state.message)) {
        state.authState = 'interactive_required';
        state.recoverable = false;
      } else if (status === 412 || /验证码|captcha|风控|risk/i.test(state.message)) {
        state.authState = 'risk_controlled';
        state.recoverable = false;
      }
    }
  })();
  return JSON.stringify(state);
})();
