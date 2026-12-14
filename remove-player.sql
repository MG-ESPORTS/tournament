BEGIN;
CREATE OR REPLACE FUNCTION public.mg_remove_player(p_tournament uuid,p_player text,p_th integer,p_revision integer,p_allow_reset boolean)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE v integer; s jsonb;
BEGIN
 IF NOT coalesce(public.is_admin(),false) THEN RAISE EXCEPTION 'Administrator required'; END IF;
 IF p_th IS NULL OR p_th NOT IN (17,18,19) THEN RAISE EXCEPTION 'Invalid Town Hall'; END IF;
 PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_tournament::text||':'||p_th::text,0));
 SELECT revision,state INTO v,s FROM public.mg_bracket_state WHERE tournament_id=p_tournament AND town_hall=p_th;
 IF coalesce(v,0) IS DISTINCT FROM p_revision THEN RAISE EXCEPTION 'Bracket changed. Refresh first.'; END IF;
 IF (coalesce(s->'winners','{}'::jsonb) <> '{}'::jsonb OR coalesce(s->'published','false'::jsonb) = 'true'::jsonb) AND p_allow_reset IS DISTINCT FROM true THEN RAISE EXCEPTION 'Existing results require reset confirmation. Refresh first.'; END IF;
 DELETE FROM public.registrations WHERE id::text=p_player AND tournament_id=p_tournament AND town_hall=p_th;
 IF NOT FOUND THEN RAISE EXCEPTION 'Player not found. Refresh first.'; END IF;
 INSERT INTO public.mg_bracket_state(tournament_id,town_hall,state,revision)
 VALUES(p_tournament,p_th,pg_catalog.jsonb_build_object('seeds',coalesce((SELECT pg_catalog.jsonb_agg(x.value ORDER BY x.ord) FROM pg_catalog.jsonb_array_elements(coalesce(s->'seeds','[]'::jsonb)) WITH ORDINALITY AS x(value,ord) WHERE x.value #>> '{}' <> p_player),'[]'::jsonb),'winners','{}'::jsonb,'published',false),coalesce(v,0)+1)
 ON CONFLICT(tournament_id,town_hall) DO UPDATE SET state=excluded.state,revision=excluded.revision;
 DELETE FROM public.public_knockout_brackets WHERE tournament_id=p_tournament AND town_hall=p_th;
END; $$;
REVOKE ALL ON FUNCTION public.mg_remove_player(uuid,text,integer,integer,boolean) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.mg_remove_player(uuid,text,integer,integer,boolean) TO authenticated;
COMMIT;
NOTIFY pgrst,'reload schema';
