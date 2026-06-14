# 학교 출석 체크 사이트 - Vercel 환경변수 버전

이 버전은 Supabase URL과 anon key를 사이트 화면에 직접 입력하지 않고, Vercel 프로젝트의 Environment Variables에 넣어서 사용합니다.

## GitHub에 올릴 파일

저장소 최상단에 아래 파일/폴더를 그대로 올리세요.

- `index.html`
- `api/config.js`
- `vercel.json`
- `supabase-schema.sql` (Supabase SQL Editor에서 복사용. 배포에 꼭 필요하지는 않음)

## Supabase SQL 실행

Supabase Dashboard → SQL Editor → New query에 `supabase-schema.sql` 내용을 전체 복사해서 실행하세요.

기본 설정:

- 반 코드: `demo-class`
- 관리자 PIN: `1234`

## Vercel 환경변수 설정

Vercel 프로젝트 → Settings → Environment Variables에서 아래 3개를 추가하세요.

| Name | Value |
|---|---|
| `SUPABASE_URL` | Supabase Project URL |
| `SUPABASE_ANON_KEY` | Supabase Publishable key 또는 anon public key |
| `CLASS_CODE` | `demo-class` 또는 직접 만든 반 코드 |

환경변수를 추가한 뒤 Vercel에서 Redeploy 해야 적용됩니다.

주의: Supabase `service_role` key 또는 `secret` key는 절대 넣지 마세요.
