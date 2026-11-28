-- D-082: separate challenge-scoped competition identity from private profile data.
-- Members see each participant's identity, avatar, points and rank. Detailed
-- peer metrics are limited to the participant themself or an analytics manager.
-- Role/permission metadata is limited to the owner or a delegated member manager.

create or replace function public.get_challenge_members(p_challenge_id uuid)
returns table(user_id uuid,display_name text,avatar_url text,role text,permissions text[],joined_at timestamptz)
language plpgsql stable security definer
set search_path = ''
as $members$
declare
  v_can_manage_members boolean;
begin
  if not public.is_challenge_member(p_challenge_id) then
    raise exception 'لا تملك حق الوصول';
  end if;

  v_can_manage_members := public.has_challenge_permission(
    p_challenge_id, 'manage_members'
  );

  return query
  select
    cm.user_id,
    p.display_name,
    p.avatar_url,
    case when v_can_manage_members then cm.role else null::text end,
    case when v_can_manage_members then cm.permissions else null::text[] end,
    cm.created_at
  from public.challenge_members cm
  join public.profiles p on p.id = cm.user_id
  where cm.challenge_id = p_challenge_id
  order by
    case when v_can_manage_members then
      case cm.role when 'owner' then 0 when 'moderator' then 1
        when 'assistant' then 2 else 3 end
    else 3 end,
    cm.created_at;
end;
$members$;

create or replace function public.get_challenge_leaderboard(p_challenge_id uuid)
returns table(
  user_id uuid,display_name text,avatar_url text,points integer,possible_points integer,
  adherence_pct numeric,full_days integer,habits_done integer,pages_read integer,best_streak integer
)
language plpgsql stable security definer
set search_path = ''
as $leaderboard$
#variable_conflict use_column
declare
  v_start date; v_end date; v_today date;
  v_user_id uuid := (select auth.uid());
  v_can_view_analytics boolean := false;
begin
  if not public.is_challenge_member(p_challenge_id) then
    raise exception 'ليس لديك صلاحية الوصول إلى هذا التحدّي';
  end if;

  v_can_view_analytics := public.has_challenge_permission(
    p_challenge_id, 'view_analytics'
  );
  select start_date,end_date into v_start,v_end from public.challenges where id=p_challenge_id;
  if v_start is null then raise exception 'التحدّي غير موجود'; end if;
  v_today:=least(v_end,(now() at time zone 'Africa/Algiers')::date);
  if v_today<v_start then v_today:=v_start-1; end if;

  return query
  with calendar as (
    select gs.day_date::date day_date
    from generate_series(v_start::timestamp,v_today::timestamp,interval '1 day') gs(day_date)
    where v_today>=v_start
  ), member_days as (
    select cm.user_id,cal.day_date,
      coalesce(sum(h.points) filter(where h.id is not null),0)::integer expected_points,
      coalesce(sum(hc.points_awarded) filter(where hc.habit_id is not null),0)::integer day_points,
      count(hc.habit_id)::integer day_completions,
      count(h.id) filter(where h.is_required)::integer required_total,
      count(hc.habit_id) filter(where h.is_required)::integer required_done
    from public.challenge_members cm
    cross join calendar cal
    left join public.habits h on h.challenge_id=p_challenge_id
      and cal.day_date>=h.active_from
      and (h.active_until is null or cal.day_date<=h.active_until)
      and (not h.is_fasting or extract(isodow from cal.day_date) in (1,4))
    left join public.habit_completions hc on hc.challenge_id=p_challenge_id
      and hc.user_id=cm.user_id and hc.habit_id=h.id and hc.log_date=cal.day_date
    where cm.challenge_id=p_challenge_id
    group by cm.user_id,cal.day_date
  ), streak_days as (
    select user_id,day_date,day_date-(row_number() over(partition by user_id order by day_date))::integer grp
    from member_days where required_total>0 and required_done=required_total
  ), streaks as (
    select user_id,max(streak_count)::integer best_streak
    from (select user_id,grp,count(*) streak_count from streak_days group by user_id,grp) s
    group by user_id
  ), totals as (
    select cm.user_id,
      coalesce(sum(md.day_points),0)::integer points,
      coalesce(sum(md.expected_points),0)::integer possible_points,
      coalesce(count(*) filter(where md.required_total>0 and md.required_done=md.required_total),0)::integer full_days,
      coalesce(sum(md.day_completions),0)::integer habits_done
    from public.challenge_members cm
    left join member_days md on md.user_id=cm.user_id
    where cm.challenge_id=p_challenge_id
    group by cm.user_id
  ), reading as (
    select user_id,sum(pages_read)::integer pages
    from public.reading_logs where challenge_id=p_challenge_id and log_date between v_start and v_today
    group by user_id
  )
  select
    t.user_id,
    p.display_name,
    p.avatar_url,
    t.points,
    case when v_can_view_analytics or t.user_id = v_user_id
      then t.possible_points else null::integer end,
    case when v_can_view_analytics or t.user_id = v_user_id
      then case when t.possible_points = 0 then 0
        else round(t.points::numeric / t.possible_points * 100, 1) end
      else null::numeric end,
    case when v_can_view_analytics or t.user_id = v_user_id
      then t.full_days else null::integer end,
    case when v_can_view_analytics or t.user_id = v_user_id
      then t.habits_done else null::integer end,
    case when v_can_view_analytics or t.user_id = v_user_id
      then coalesce(r.pages, 0) else null::integer end,
    case when v_can_view_analytics or t.user_id = v_user_id
      then coalesce(s.best_streak, 0) else null::integer end
  from totals t join public.profiles p on p.id=t.user_id
  left join reading r on r.user_id=t.user_id
  left join streaks s on s.user_id=t.user_id
  order by t.points desc,p.display_name;
end;
$leaderboard$;

revoke all on function public.get_challenge_members(uuid)
  from public, anon, authenticated;
grant execute on function public.get_challenge_members(uuid) to authenticated;

revoke all on function public.get_challenge_leaderboard(uuid)
  from public, anon, authenticated;
grant execute on function public.get_challenge_leaderboard(uuid) to authenticated;
