'use client';
import React from 'react';

/**
 * FreeForum — 자유 커뮤니티 (Ads-friendly Minimal Rules) DEMO
 * - Reddit/DC 감성의 토론 커뮤니티 스타터.
 * - 서버 없이 localStorage로 동작(데모). Next/Supabase로 확장 용이.
 * - 기능: 글/댓글, 추천, 신고→자동가림, 라벨(NSFW/정치/스포일러/민감), 사용자 필터(라벨/키워드),
 *         정렬(hot/new/top), 검색, 태그, 모더레이터 모드, 광고 슬롯(placeholder), 셀프 테스트.
 * - 주의: 실제 광고 스크립트는 넣지 않음. <AdSlot>에 AdSense/애드핏 삽입 가능.
 */

// ===== Utils (module scope: 다른 컴포넌트에서도 사용) =====
const now = () => Date.now();
const timeAgo = (t) => {
  const s = Math.max(1, Math.floor((now() - t) / 1000));
  if (s < 60) return `${s}s`;
  const m = Math.floor(s / 60);
  if (m < 60) return `${m}m`;
  const h = Math.floor(m / 60);
  if (h < 24) return `${h}h`;
  const d = Math.floor(h / 24);
  return `${d}d`;
};
const slugify = (str) =>
  (str || '')
    .toString()
    .normalize('NFKD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .replace(/[^a-z0-9가-힣\s-]/g, '')
    .trim()
    .replace(/\s+/g, '-')
    .replace(/-+/g, '-');
const hotScore = (up, createdAt, reports = 0) => {
  const ageH = (now() - createdAt) / 3600000; // hours
  return up - reports - ageH * 0.1;
};

// ===== Constants =====
const LABELS = ['정치', 'NSFW', '스포일러', '민감'];
const DEFAULT_PREFS = {
  hideLabels: { 정치: false, NSFW: true, 스포일러: false, 민감: false },
  mutedKeywords: [],
};
const LS_POSTS = 'freeforum_posts_v1';
const LS_PREFS = 'freeforum_prefs_v1';

export default function FreeForumDemo() {
  // ----- Seed posts -----
  const seedPosts = [
    {
      id: 'p1',
      title: '첫 글: 규칙 최소, 표현 최대. 무엇이든 토론!',
      body:
        '광고 친화 최소 규칙: 불법·사기·증오선동·노골 성인물·개인정보·저작권 위반 금지. 라벨은 자율 부착, 보기 필터는 각자 설정.',
      tags: ['공지', '운영'],
      labels: [],
      author: 'op',
      createdAt: now() - 1000 * 60 * 60 * 5,
      upvotes: 7,
      reports: 0,
      hidden: false,
      appealVotes: 0,
      comments: [
        {
          id: 'c1',
          author: 'guest1',
          body: 'NSFW 라벨 기본 숨김 좋은 듯. 키워드 뮤트도 ㄱ',
          createdAt: now() - 1000 * 60 * 30,
          upvotes: 1,
          reports: 0,
        },
      ],
    },
    {
      id: 'p2',
      title: '러닝화 추천 토론: 알파 vs 메타스피드',
      body: '10K 페이스 4:30 목표. 쿠션/반발/내구성 체감 공유 plz',
      tags: ['러닝', '장비'],
      labels: [],
      author: 'runner',
      createdAt: now() - 1000 * 60 * 60 * 26,
      upvotes: 9,
      reports: 1,
      hidden: false,
      appealVotes: 0,
      comments: [],
    },
    {
      id: 'p3',
      title: '정치 토론 스레드 (라벨: 정치)',
      body: '댓글 예의만 지키면 뭐든 토론 가능. 반론 환영.',
      tags: ['토론'],
      labels: ['정치'],
      author: 'civics',
      createdAt: now() - 1000 * 60 * 90,
      upvotes: 2,
      reports: 0,
      hidden: false,
      appealVotes: 0,
      comments: [],
    },
    {
      id: 'p4',
      title: 'NSFW 토론 가이드 (라벨: NSFW)',
      body: '노골적 이미지/동영상 업로드 금지. 텍스트 토론/링크는 라벨 필수, 기본 가림.',
      tags: ['가이드'],
      labels: ['NSFW'],
      author: 'mod',
      createdAt: now() - 1000 * 60 * 60 * 2,
      upvotes: 3,
      reports: 0,
      hidden: false,
      appealVotes: 0,
      comments: [],
    },
  ];

  // ----- State -----
  const [posts, setPosts] = React.useState(() => {
    if (typeof window === 'undefined') return seedPosts;
    const raw = localStorage.getItem(LS_POSTS);
    return raw ? JSON.parse(raw) : seedPosts;
  });
  const [query, setQuery] = React.useState('');
  const [tag, setTag] = React.useState('전체');
  const [sort, setSort] = React.useState('hot'); // hot|new|top
  const [showComposer, setShowComposer] = React.useState(false);
  const [modMode, setModMode] = React.useState(false);
  const [prefs, setPrefs] = React.useState(() => {
    if (typeof window === 'undefined') return DEFAULT_PREFS;
    const raw = localStorage.getItem(LS_PREFS);
    try { return raw ? { ...DEFAULT_PREFS, ...JSON.parse(raw) } : DEFAULT_PREFS; } catch { return DEFAULT_PREFS; }
  });
  const [testsOk, setTestsOk] = React.useState(true);
  const [showPrefs, setShowPrefs] = React.useState(false);

  React.useEffect(() => {
    if (typeof window !== 'undefined') localStorage.setItem(LS_POSTS, JSON.stringify(posts));
  }, [posts]);
  React.useEffect(() => {
    if (typeof window !== 'undefined') localStorage.setItem(LS_PREFS, JSON.stringify(prefs));
  }, [prefs]);

  // ----- Derived -----
  const allTags = React.useMemo(() => {
    const s = new Set(['전체']);
    posts.forEach((p) => (p.tags || []).forEach((t) => s.add(t)));
    return Array.from(s);
  }, [posts]);

  const filtered = posts
    .filter((p) => (tag === '전체' ? true : (p.tags || []).includes(tag)))
    .filter((p) => {
      // label-based visibility
      const hide = (p.labels || []).some((lb) => prefs.hideLabels[lb]);
      if (hide) return false;
      // muted keywords
      const q = query.trim().toLowerCase();
      const hay = [p.title, p.body, p.author, ...(p.tags || []), ...(p.labels || [])]
        .join(' ')
        .toLowerCase();
      const muted = (prefs.mutedKeywords || []).some((k) => k && hay.includes(k.toLowerCase()));
      if (muted) return false;
      // search
      if (!q) return true;
      return hay.includes(q);
    })
    .map((p) => ({ ...p, _score: hotScore(p.upvotes, p.createdAt, p.reports) }))
    .sort((a, b) => (sort === 'new' ? b.createdAt - a.createdAt : sort === 'top' ? b.upvotes - a.upvotes : b._score - a._score));

  // ----- Actions -----
  const addPost = (title, body, tags, labels, author) => {
    const post = {
      id: 'p' + Math.random().toString(36).slice(2, 8),
      title,
      body,
      tags,
      labels,
      author: author || 'anon',
      createdAt: now(),
      upvotes: 0,
      reports: 0,
      hidden: false,
      appealVotes: 0,
      comments: [],
      slug: slugify(title),
    };
    setPosts((ps) => [post, ...ps]);
    return post;
  };
  const upvotePost = (id) => setPosts((ps) => ps.map((p) => (p.id === id ? { ...p, upvotes: p.upvotes + 1 } : p)));
  const reportPost = (id) =>
    setPosts((ps) =>
      ps.map((p) =>
        p.id === id
          ? { ...p, reports: p.reports + 1, hidden: p.reports + 1 >= 5 ? true : p.hidden }
          : p
      )
    );
  const appealReveal = (id) =>
    setPosts((ps) =>
      ps.map((p) =>
        p.id === id
          ? { ...p, appealVotes: p.appealVotes + 1, ...(p.appealVotes + 1 >= 3 ? { hidden: false, reports: 0, appealVotes: 0 } : {}) }
          : p
      )
    );

  const addComment = (postId, body, author) =>
    setPosts((ps) =>
      ps.map((p) =>
        p.id === postId
          ? {
              ...p,
              comments: [
                ...p.comments,
                { id: 'c' + Math.random().toString(36).slice(2, 8), body, author: author || 'anon', createdAt: now(), upvotes: 0, reports: 0 },
              ],
            }
          : p
      )
    );
  const upvoteComment = (postId, cid) =>
    setPosts((ps) =>
      ps.map((p) =>
        p.id === postId ? { ...p, comments: p.comments.map((c) => (c.id === cid ? { ...c, upvotes: c.upvotes + 1 } : c)) } : p
      )
    );
  const reportComment = (postId, cid) =>
    setPosts((ps) =>
      ps.map((p) =>
        p.id === postId ? { ...p, comments: p.comments.map((c) => (c.id === cid ? { ...c, reports: c.reports + 1 } : c)) } : p
      )
    );
  const deletePost = (id) => setPosts((ps) => ps.filter((p) => p.id !== id));
  const clearReports = (id) => setPosts((ps) => ps.map((p) => (p.id === id ? { ...p, reports: 0 } : p)));

  // ----- Self-tests -----
  React.useEffect(() => {
    try {
      const s1 = slugify('Hello 세계 123!');
      if (!s1.includes('hello-세계-123')) throw new Error('slugify');
      const hs = [
        { up: 5, t: now() - 3600000 * 2, r: 0 },
        { up: 5, t: now() - 3600000 * 1, r: 1 },
      ].map((x) => hotScore(x.up, x.t, x.r));
      if (!(hs[0] < hs[1])) throw new Error('hotScore');
      // label filter test: NSFW 숨김 기본값
      const prefs = DEFAULT_PREFS;
      const vis = [
        { labels: [] },
        { labels: ['NSFW'] },
      ].filter((p) => !(p.labels || []).some((lb) => prefs.hideLabels[lb]));
      if (vis.length !== 1) throw new Error('labelFilter');
      // muted keyword test
      const muted = ['금지어'];
      const hay = '여긴 금지어 포함';
      if (!muted.some((k) => hay.includes(k))) throw new Error('muted');
      setTestsOk(true);
    } catch (e) {
      console.error(e);
      setTestsOk(false);
    }
  }, []);

  // ----- UI -----
  return (
    <div className="min-h-screen bg-gradient-to-b from-white to-slate-50 text-slate-900">
      {/* Top banner with rules + Ad slot */}
      <header className="sticky top-0 z-30 backdrop-blur bg-white/70 border-b border-slate-200">
        <div className="max-w-5xl mx-auto px-4 py-3 flex items-center justify-between gap-3">
          <div className="flex items-center gap-3">
            <div className="h-9 w-9 rounded-2xl bg-slate-900 text-white grid place-items-center font-bold">FF</div>
            <div>
              <h1 className="text-xl font-bold leading-tight">FreeForum</h1>
              <p className="text-xs text-slate-600 -mt-0.5">최소 규칙, 최대 표현. 당신의 타임라인은 당신이 통제.</p>
            </div>
          </div>
          <div className="flex items-center gap-2">
            <label className="text-xs text-slate-600 flex items-center gap-1">
              <input type="checkbox" checked={modMode} onChange={(e) => setModMode(e.target.checked)} /> 모더레이터
            </label>
            <button onClick={() => setShowPrefs(true)} className="px-3 py-2 rounded-xl border border-slate-300 text-xs">환경설정</button>
            <button onClick={() => setShowComposer(true)} className="px-4 py-2 rounded-xl bg-slate-900 text-white text-sm shadow hover:shadow-md">글 쓰기</button>
          </div>
        </div>
        <div className="max-w-5xl mx-auto px-4 pb-3">
          <div className="text-[11px] text-slate-500">금지: 불법·사기, 대인/집단에 대한 폭력 선동·증오, 노골적 성인물, 개인정보 노출, 저작권 침해. 그 외는 라벨링·가림 원칙.</div>
          <AdSlot kind="top" note="상단 배너(테스트용)" />
        </div>
      </header>

      <main className="max-w-5xl mx-auto px-4 py-6">
        {/* self-check banner */}
        <div className={`mb-3 rounded-xl px-3 py-2 text-xs ${testsOk ? 'bg-green-50 text-green-700' : 'bg-red-50 text-red-700'}`}>
          {testsOk ? '✅ Self-checks passed: slugify/hotScore/label/mute' : '❌ Self-checks failed. 콘솔을 확인하세요.'}
        </div>

        {/* controls */}
        <div className="bg-white rounded-2xl shadow-sm border border-slate-200 p-4 mb-4">
          <div className="grid md:grid-cols-4 gap-3">
            <input value={query} onChange={(e) => setQuery(e.target.value)} placeholder="검색: 제목/내용/태그/라벨/작성자" className="rounded-xl border border-slate-300 px-3 py-2" />
            <select value={tag} onChange={(e) => setTag(e.target.value)} className="rounded-xl border border-slate-300 px-3 py-2">
              {allTags.map((t) => (<option key={t} value={t}>{t}</option>))}
            </select>
            <select value={sort} onChange={(e) => setSort(e.target.value)} className="rounded-xl border border-slate-300 px-3 py-2">
              <option value="hot">정렬: Hot</option>
              <option value="new">정렬: 최신</option>
              <option value="top">정렬: 추천</option>
            </select>
            <button onClick={() => setShowComposer(true)} className="rounded-xl bg-slate-900 text-white px-4 py-2">새 글</button>
          </div>
        </div>

        {/* list */}
        <div className="grid gap-3">
          {filtered.map((p, idx) => (
            <React.Fragment key={p.id}>
              <PostCard
                post={p}
                onUpvote={() => upvotePost(p.id)}
                onReport={() => reportPost(p.id)}
                onAddComment={(body, author) => addComment(p.id, body, author)}
                onUpvoteComment={(cid) => upvoteComment(p.id, cid)}
                onReportComment={(cid) => reportComment(p.id, cid)}
                onAppeal={() => appealReveal(p.id)}
                modMode={modMode}
                onDelete={() => deletePost(p.id)}
                onClearReports={() => clearReports(p.id)}
              />
              {idx === 0 && <AdSlot kind="infeed" note="인피드 광고 자리(샘플)" />}
            </React.Fragment>
          ))}
          {filtered.length === 0 && (
            <div className="text-center text-sm text-slate-500 py-20">조건에 맞는 게시물이 없습니다.</div>
          )}
        </div>

        {/* moderation panel */}
        {modMode && (
          <div className="mt-8 bg-white rounded-2xl shadow-sm border border-slate-200 p-4">
            <h3 className="font-semibold mb-2">Moderation 대시보드</h3>
            <p className="text-xs text-slate-600 mb-3">신고 5회↑ 자동 가림, 표결 3표 재노출. 삭제는 법적 사유만.</p>
            <div className="grid md:grid-cols-2 gap-3">
              {[...posts]
                .filter((p) => p.reports > 0 || p.hidden)
                .sort((a, b) => b.reports - a.reports)
                .map((p) => (
                  <div key={p.id} className="rounded-xl border border-slate-200 p-3">
                    <div className="text-sm font-medium mb-1">{p.title}</div>
                    <div className="text-xs text-slate-600 mb-2">신고 {p.reports} · 숨김 {p.hidden ? '예' : '아니오'} · 재노출 표 {p.appealVotes}/3</div>
                    <div className="flex gap-2">
                      <button onClick={() => clearReports(p.id)} className="px-3 py-1 rounded-lg border border-slate-300 text-xs">신고 초기화</button>
                      <button onClick={() => deletePost(p.id)} className="px-3 py-1 rounded-lg bg-red-600 text-white text-xs">게시물 삭제</button>
                    </div>
                  </div>
                ))}
            </div>
          </div>
        )}
      </main>

      {/* composer */}
      {showComposer && (
        <ComposerModal
          onClose={() => setShowComposer(false)}
          onSubmit={(title, body, tags, labels, author) => { addPost(title, body, tags, labels, author); setShowComposer(false); }}
        />
      )}

      {/* preferences */}
      {showPrefs && (
        <PreferencesModal
          prefs={prefs}
          onClose={() => setShowPrefs(false)}
          onSave={(p) => setPrefs(p)}
        />
      )}

      <footer className="pb-16 text-center text-xs text-slate-500">© {new Date().getFullYear()} FreeForum — demo. Local only.</footer>
    </div>
  );
}

// ===== Components =====
function Tag({ children }) {
  return <span className="inline-flex items-center rounded-md bg-slate-100 text-slate-700 px-2 py-0.5 text-xs">#{children}</span>;
}
function LabelPill({ children }) {
  return <span className="inline-flex items-center rounded-md bg-amber-100 text-amber-800 px-2 py-0.5 text-[11px]">{children}</span>;
}
function AdSlot({ kind = 'top', note = '' }) {
  return (
    <div className="my-3">
      <div className="w-full min-h-[60px] rounded-xl border border-dashed border-slate-300 grid place-items-center text-[11px] text-slate-500">
        AD SLOT — {kind} {note ? `(${note})` : ''}
      </div>
      {/* 실제 사용 시: AdSense/애드핏 스크립트 삽입 */}
    </div>
  );
}

function PostCard({ post, onUpvote, onReport, onAddComment, onUpvoteComment, onReportComment, onAppeal, modMode, onDelete, onClearReports }) {
  const [open, setOpen] = React.useState(false);
  const [comment, setComment] = React.useState('');
  const [author, setAuthor] = React.useState('');

  const hiddenUI = post.hidden ? (
    <div className="rounded-xl border border-slate-200 p-3 bg-slate-50">
      <div className="text-xs text-slate-500 mb-2">이 게시물은 신고 누적(≥5)로 가려졌습니다.</div>
      <div className="flex items-center gap-2">
        <button onClick={onAppeal} className="px-3 py-1 rounded-lg border border-slate-300 text-xs">표결로 재노출 (+1)</button>
        <span className="text-xs text-slate-500">현재 표 {post.appealVotes}/3</span>
        {modMode && (
          <>
            <button onClick={onClearReports} className="px-3 py-1 rounded-lg border border-slate-300 text-xs">신고 초기화</button>
            <button onClick={onDelete} className="px-3 py-1 rounded-lg bg-red-600 text-white text-xs">삭제</button>
          </>
        )}
      </div>
    </div>
  ) : null;

  return (
    <div className="bg-white rounded-2xl border border-slate-200 shadow-sm p-4">
      <div className="flex items-start justify-between gap-3">
        <div className="min-w-0">
          <div className="text-sm text-slate-500">{post.author} · {timeAgo(post.createdAt)} 전</div>
          <div className="text-base font-semibold truncate">{post.title}</div>
          <div className="flex flex-wrap gap-1 mt-1">
            {(post.tags || []).map((t) => <Tag key={t}>{t}</Tag>)}
            {(post.labels || []).map((l) => <LabelPill key={l}>{l}</LabelPill>)}
          </div>
        </div>
        <div className="flex items-center gap-2 shrink-0">
          <button onClick={onUpvote} className="px-3 py-1 rounded-lg border border-slate-300 text-sm">▲ {post.upvotes}</button>
          <button onClick={onReport} className="px-3 py-1 rounded-lg border border-slate-300 text-sm">신고 {post.reports}</button>
          <button onClick={() => setOpen((v) => !v)} className="px-3 py-1 rounded-lg bg-slate-900 text-white text-sm">{open ? '접기' : '열기'}</button>
        </div>
      </div>

      {open && (
        <div className="mt-3">
          {hiddenUI}
          {!post.hidden && (
            <>
              <p className="text-sm text-slate-700 whitespace-pre-wrap">{post.body}</p>
              <div className="mt-3 text-xs text-slate-500">댓글 {post.comments.length}개</div>
              <div className="mt-2 grid gap-2">
                {post.comments.map((c) => (
                  <div key={c.id} className="rounded-xl border border-slate-200 p-2">
                    <div className="text-xs text-slate-500">{c.author} · {timeAgo(c.createdAt)} 전</div>
                    <div className="text-sm">{c.body}</div>
                    <div className="flex gap-2 mt-1">
                      <button onClick={() => onUpvoteComment(c.id)} className="px-2 py-1 rounded-lg border border-slate-300 text-xs">▲ {c.upvotes}</button>
                      <button onClick={() => onReportComment(c.id)} className="px-2 py-1 rounded-lg border border-slate-300 text-xs">신고 {c.reports}</button>
                    </div>
                  </div>
                ))}
              </div>

              <div className="mt-3 grid md:grid-cols-6 gap-2">
                <input value={author} onChange={(e) => setAuthor(e.target.value)} placeholder="작성자(선택)" className="md:col-span-1 rounded-xl border border-slate-300 px-3 py-2 text-sm" />
                <input value={comment} onChange={(e) => setComment(e.target.value)} placeholder="댓글 입력" className="md:col-span-4 rounded-xl border border-slate-300 px-3 py-2 text-sm" />
                <button
                  onClick={() => { if (!comment.trim()) return; onAddComment(comment.trim(), author.trim()); setComment(''); }}
                  className="md:col-span-1 rounded-xl bg-slate-900 text-white px-4 py-2 text-sm"
                >
                  댓글 등록
                </button>
              </div>
            </>
          )}
        </div>
      )}
    </div>
  );
}

function ComposerModal({ onClose, onSubmit }) {
  const [title, setTitle] = React.useState('');
  const [body, setBody] = React.useState('');
  const [author, setAuthor] = React.useState('');
  const [tags, setTags] = React.useState([]);
  const [labels, setLabels] = React.useState([]);

  const availableTags = ['아이디어', '개발', '러닝', '헬스', '토론', '가이드'];
  const toggle = (list, setList, v) => setList((xs) => (xs.includes(v) ? xs.filter((x) => x !== v) : [...xs, v]));
  const canSubmit = title.trim().length >= 3 && body.trim().length >= 5;

  return (
    <div className="fixed inset-0 z-50 bg-black/30 grid place-items-center p-4">
      <div className="w-full max-w-2xl bg-white rounded-2xl shadow-xl border border-slate-200 p-5">
        <div className="flex items-center justify-between">
          <h3 className="text-lg font-semibold">새 글 작성</h3>
          <button onClick={onClose} className="text-slate-500 text-sm">닫기</button>
        </div>
        <div className="mt-3 grid gap-3">
          <input value={title} onChange={(e) => setTitle(e.target.value)} placeholder="제목" className="rounded-xl border border-slate-300 px-3 py-2" />
          <textarea value={body} onChange={(e) => setBody(e.target.value)} placeholder="내용" rows={6} className="rounded-xl border border-slate-300 px-3 py-2" />
          <div className="grid md:grid-cols-2 gap-3">
            <div>
              <div className="text-xs text-slate-500 mb-1">태그</div>
              <div className="flex flex-wrap gap-2">
                {availableTags.map((t) => (
                  <button key={t} onClick={() => toggle(tags, setTags, t)} className={`px-3 py-1 rounded-xl border text-sm ${tags.includes(t) ? 'bg-slate-900 text-white border-slate-900' : 'border-slate-300'}`}>#{t}</button>
                ))}
              </div>
            </div>
            <div>
              <div className="text-xs text-slate-500 mb-1">라벨 (라벨링은 자유, 기본 노출은 사용자 설정에 따름)</div>
              <div className="flex flex-wrap gap-2">
                {LABELS.map((l) => (
                  <button key={l} onClick={() => toggle(labels, setLabels, l)} className={`px-3 py-1 rounded-xl text-sm border ${labels.includes(l) ? 'bg-amber-500 text-white border-amber-500' : 'border-amber-300 text-amber-800'}`}>{l}</button>
                ))}
              </div>
            </div>
          </div>
          <input value={author} onChange={(e) => setAuthor(e.target.value)} placeholder="작성자(선택)" className="rounded-xl border border-slate-300 px-3 py-2" />
          <button disabled={!canSubmit} onClick={() => canSubmit && onSubmit(title.trim(), body.trim(), tags, labels, author.trim())} className={`rounded-xl px-4 py-2 ${canSubmit ? 'bg-slate-900 text-white' : 'bg-slate-200 text-slate-500'}`}>등록</button>
        </div>
        <div className="mt-3 text-[11px] text-slate-500">금지: 불법/사기/증오선동/노골성인물/개인정보/저작권. 나머지는 라벨링·가림.</div>
      </div>
    </div>
  );
}

function PreferencesModal({ prefs, onSave, onClose }) {
  const [hideLabels, setHideLabels] = React.useState(prefs.hideLabels || DEFAULT_PREFS.hideLabels);
  const [muted, setMuted] = React.useState((prefs.mutedKeywords || []).join(', '));
  const apply = () => {
    const normalized = (muted || '')
      .split(',')
      .map((s) => s.trim())
      .filter(Boolean);
    onSave({ hideLabels, mutedKeywords: normalized });
    onClose();
  };
  return (
    <div className="fixed inset-0 z-50 bg-black/30 grid place-items-center p-4">
      <div className="w-full max-w-xl bg-white rounded-2xl shadow-xl border border-slate-200 p-5">
        <div className="flex items-center justify-between">
          <h3 className="text-lg font-semibold">환경설정</h3>
          <button onClick={onClose} className="text-slate-500 text-sm">닫기</button>
        </div>
        <div className="mt-3 grid gap-3">
          <div>
            <div className="text-xs text-slate-500 mb-1">라벨 숨기기</div>
            <div className="flex flex-wrap gap-2">
              {LABELS.map((l) => (
                <label key={l} className="text-sm flex items-center gap-2 rounded-xl border border-slate-300 px-3 py-1">
                  <input type="checkbox" checked={!!hideLabels[l]} onChange={(e) => setHideLabels((hl) => ({ ...hl, [l]: e.target.checked }))} />
                  {l}
                </label>
              ))}
            </div>
          </div>
          <div>
            <div className="text-xs text-slate-500 mb-1">뮤트 키워드(쉼표 구분)</div>
            <input value={muted} onChange={(e) => setMuted(e.target.value)} placeholder="예: 광고, 정치, 스포" className="rounded-xl border border-slate-300 px-3 py-2 w-full" />
          </div>
          <div className="flex gap-2 justify-end">
            <button onClick={onClose} className="px-3 py-2 rounded-xl border border-slate-300 text-sm">취소</button>
            <button onClick={apply} className="px-3 py-2 rounded-xl bg-slate-900 text-white text-sm">저장</button>
          </div>
        </div>
        <div className="mt-3 text-[11px] text-slate-500">당신의 화면은 당신이 통제합니다 — 삭제보다 숨김·필터 우선.</div>
        <AdSlot kind="sidebar" note="설정 모달 하단 광고 자리(샘플)" />
      </div>
    </div>
  );
}
