-- Each doctor sees only their own rows. Signed-out users see nothing.

create table public.patients (
  id uuid primary key default gen_random_uuid(),
  doctor_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  code text not null check (char_length(code) between 1 and 40),
  name text not null check (char_length(name) between 1 and 100),
  age int not null check (age between 10 and 60),
  height_cm int not null check (height_cm between 100 and 220),
  -- Before pregnancy or at booking; BMI is worked out from this.
  weight_kg numeric(4, 1) not null check (weight_kg between 25 and 250),
  previous_births int not null default 0 check (previous_births between 0 and 20),
  due_date date not null,
  history text[] not null default '{}' check (history <@ array[
    'previous_stillbirth', 'previous_growth_restriction', 'previous_abruption',
    'previous_caesarean', 'diabetes', 'chronic_hypertension', 'tobacco', 'ivf',
    'multiple_pregnancy']),
  delivered_on date,
  created_at timestamptz not null default now(),
  unique (doctor_id, code),
  unique (id, doctor_id)
);

-- The two-column foreign keys stop a doctor attaching a visit or appointment
-- to another doctor's patient, even if they learn its id.
create table public.visits (
  id uuid primary key default gen_random_uuid(),
  doctor_id uuid not null default auth.uid(),
  patient_id uuid not null,
  visit_date date not null default current_date,
  weight_kg numeric(4, 1) check (weight_kg between 25 and 250),
  systolic int check (systolic between 60 and 260),
  diastolic int check (diastolic between 30 and 180),
  findings text[] not null default '{}' check (findings <@ array[
    'gestational_diabetes', 'preeclampsia', 'small_baby', 'reduced_movements',
    'bleeding', 'leaking_fluid', 'abdominal_pain', 'headache_vision']),
  notes text not null default '' check (char_length(notes) <= 1000),
  created_at timestamptz not null default now(),
  foreign key (patient_id, doctor_id) references public.patients (id, doctor_id) on delete cascade
);

create table public.appointments (
  id uuid primary key default gen_random_uuid(),
  doctor_id uuid not null default auth.uid(),
  patient_id uuid not null,
  starts_at timestamptz not null,
  purpose text not null check (char_length(purpose) between 1 and 120),
  done boolean not null default false,
  created_at timestamptz not null default now(),
  foreign key (patient_id, doctor_id) references public.patients (id, doctor_id) on delete cascade
);

create index on public.visits (patient_id, doctor_id);
create index on public.visits (doctor_id);
create index on public.appointments (patient_id, doctor_id);
create index on public.appointments (doctor_id);

alter table public.patients enable row level security;
alter table public.visits enable row level security;
alter table public.appointments enable row level security;

create policy "doctor owns patients" on public.patients for all to authenticated
  using (doctor_id = (select auth.uid())) with check (doctor_id = (select auth.uid()));
create policy "doctor owns visits" on public.visits for all to authenticated
  using (doctor_id = (select auth.uid())) with check (doctor_id = (select auth.uid()));
create policy "doctor owns appointments" on public.appointments for all to authenticated
  using (doctor_id = (select auth.uid())) with check (doctor_id = (select auth.uid()));

revoke all on public.patients, public.visits, public.appointments from anon;
grant select, insert, update, delete
  on public.patients, public.visits, public.appointments to authenticated;
