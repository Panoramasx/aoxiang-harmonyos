(function () {
  const mode = '__MODE__';
  const stateKey = '__aoxiangAssistantApiState_' + mode;
  if (window[stateKey]) {
    return JSON.stringify(window[stateKey]);
  }
  const state = { phase: 'api_waiting' };
  window[stateKey] = state;
  const request = async (url, kind) => {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 12000);
    try {
      const response = await fetch(url, {
        credentials: 'include', cache: 'no-store', signal: controller.signal,
        headers: { Accept: kind === 'text' ? 'text/html,*/*' : 'application/json' }
      });
      if (!response.ok) throw new Error('HTTP ' + response.status);
      return kind === 'text' ? response.text() : response.json();
    } finally {
      clearTimeout(timer);
    }
  };
  const findArray = (html, marker) => {
    const start = html.indexOf(marker);
    if (start < 0) return [];
    const left = html.indexOf('[', start);
    if (left < 0) return [];
    let depth = 0;
    let quote = '';
    for (let i = left; i < html.length; i++) {
      const char = html[i];
      if (quote) {
        if (char === quote && html[i - 1] !== '\\') quote = '';
      } else if (char === '"' || char === "'") {
        quote = char;
      } else if (char === '[') {
        depth++;
      } else if (char === ']') {
        depth--;
        if (depth === 0) {
          try { return JSON.parse(html.substring(left, i + 1)); } catch (_) { return []; }
        }
      }
    }
    return [];
  };
  const studentId = async () => {
    const response = await request('/student/for-std/student-portrait/getStdInfo', 'json');
    return response && response.student ? response.student.id : null;
  };
  const collectGrades = async () => {
    const id = await studentId();
    if (!id) throw new Error('studentId missing');
    const html = await request('/student/for-std/grade/sheet/', 'text');
    const semesters = findArray(html, 'semesters');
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
  const chooseSemester = (values) => {
    const now = new Date().toISOString().slice(0, 10);
    return values.find((value) => value.startDate <= now && value.endDate >= now) ||
      values.find((value) => value.startDate > now) || values[values.length - 1];
  };
  const collectSchedule = async () => {
    const id = await studentId();
    if (!id) throw new Error('studentId missing');
    const html = await request('/student/for-std/course-table', 'text');
    const values = findArray(html, 'semesters');
    const selected = chooseSemester(values);
    if (!selected) throw new Error('semester missing');
    const semester = await request('/student/ws/semester/get/' + encodeURIComponent(selected.id), 'json')
      .catch(() => selected);
    const printData = await request('/student/for-std/course-table/semester/' +
      encodeURIComponent(selected.id) + '/print-data/' + encodeURIComponent(id), 'json');
    return { semester, printData };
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
    }
  })();
  return JSON.stringify(state);
})();
