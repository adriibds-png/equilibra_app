-- Equilibra RV: permitir que un médico retire únicamente a sus pacientes.
-- Ejecutar una sola vez en Supabase > SQL Editor.

create or replace function public.remove_patient_from_my_roster(
  p_patient_id uuid
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_doctor_id uuid := auth.uid();
begin
  if v_doctor_id is null then
    raise exception 'Sesión no válida';
  end if;

  if not exists (
    select 1
    from public.user_profiles
    where id = v_doctor_id
      and role = 'Médico'
  ) then
    raise exception 'Solo un médico puede retirar pacientes';
  end if;

  update public.user_profiles
  set
    doctor_id = null,
    doctor_name = null
  where id = p_patient_id
    and role = 'Paciente'
    and doctor_id = v_doctor_id;

  if not found then
    raise exception 'El paciente no pertenece a este médico';
  end if;
end;
$$;

revoke all on function public.remove_patient_from_my_roster(uuid) from public;
grant execute on function public.remove_patient_from_my_roster(uuid)
  to authenticated;
