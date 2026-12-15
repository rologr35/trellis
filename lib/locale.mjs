// The language of what trellis writes into a project, from project.locale: en (the default) or es.
// One definition of the locale, of the pull request sections and of the issue sections, read by
// lib/blocks.mjs, by the scripts (pr-check, ratchet, issue-check, issue-close) and by hooks/keep-going.sh.

export const LOCALES = ['en', 'es'];

/** The locale of a config: es when it says es, en otherwise. */
export const localeOf = config => (config.get('project.locale') === 'es' ? 'es' : 'en');

/**
 * The sections of a pull request body, per locale: the ones `trellis pr-check` requires of every one,
 * the setback, the two it requires besides of a cycle pull request, the word of an empty one, and the
 * words that open the comment with what is pending.
 */
export const PR_SECTIONS = {
  en: {
    required: ['Summary', 'Verification'],
    setback: 'Setback',
    none: /^none\.?$/i,
    beforeMerging: 'Before merging',
    afterMerging: 'After merging',
    noneWord: 'none',
    pending: 'Pending after merging',
  },
  es: {
    required: ['Resumen', 'Verificación'],
    setback: 'Retroceso',
    none: /^nada\.?$/i,
    beforeMerging: 'Antes de mezclar',
    afterMerging: 'Después de mezclar',
    noneWord: 'nada',
    pending: 'Pendiente tras mezclar',
  },
};

/**
 * The sections a pull request body has to have: the ones of `pr.section`, or the two of a locale when none
 * is set.
 */
export function requiredSections(config, locale = localeOf(config)) {
  const set = config.all('pr.section').filter(Boolean);
  return set.length > 0 ? set : PR_SECTIONS[locale].required;
}

/**
 * The lesson line of a pull request body, per locale: its label, and the three answers it takes. The last
 * two, of the project and of trellis, say what after a colon.
 */
export const LESSON = {
  en: {label: 'Lesson', none: 'none', local: 'local', framework: 'framework'},
  es: {label: 'Lección', none: 'ninguna', local: 'local', framework: 'marco'},
};

/** The sections of an issue's plan, in order, and the labels inside them, per locale. */
export const ISSUE = {
  en: {
    sections: ['Context', 'Approved plan', 'Layers and files', 'Risks', 'Verification'],
    complexity: 'Complexity',
    outOfScope: 'Out of scope',
    source: 'Source',
    newFiles: 'New',
    dependsOn: 'Depends on',
    gates: 'Gates',
    noGates: 'none',
    needs: 'Needs',
    spend: 'Spend',
    discarded: 'Discarded',
    evidence: 'Evidence',
    probe: 'probe',
    reopen: 'Reopen',
    none: /^none\.?$/i,
    amendment: 'Amendment',
  },
  es: {
    sections: ['Contexto', 'Plan aprobado', 'Capas y ficheros', 'Riesgos', 'Verificación'],
    complexity: 'Complejidad',
    outOfScope: 'Fuera de alcance',
    source: 'Fuente',
    newFiles: 'Nuevos',
    dependsOn: 'Depende de',
    gates: 'Gates',
    noGates: 'ninguno',
    needs: 'Necesita',
    spend: 'Gasto',
    discarded: 'Descartado',
    evidence: 'Evidencia',
    probe: 'prueba',
    reopen: 'Reabrir',
    none: /^(?:nada|ningun[oa])\.?$/i,
    amendment: 'Enmienda',
  },
};

/** The sections of the comment of `trellis issue stop`, and what it says of a plan nobody started, per locale. */
export const STOP = {
  en: {
    sections: ['Done', 'Missing', 'Needs'],
    notStarted: 'the whole plan: `trellis issue claim --unattended` refused it',
    started: branches => `what is in \`${branches}\`, which its stop before this one says`,
    rest: 'the rest of the plan: `trellis issue claim --unattended --resume` refused it',
  },
  es: {
    sections: ['Hecho', 'Falta', 'Necesita'],
    notStarted: 'todo el plan: `trellis issue claim --unattended` lo rechazó',
    started: branches => `lo que hay en \`${branches}\`, que dice su parada anterior`,
    rest: 'el resto del plan: `trellis issue claim --unattended --resume` lo rechazó',
  },
};

/**
 * What hooks/keep-going.sh reads, per locale: the phrases that make a stop of an autonomous session a
 * question, matched as whole words without case, and the reason it sends back, given the word that opens a
 * line of a hard gate (ISSUE[locale].needs).
 */
export const KEEP_GOING = {
  en: {
    phrases: ['unless you object', 'shall I', 'do you want me to', 'should I'],
    reason: needs => `Autonomous session: take the default, note it for the final report, and go on. To ask for a hard gate, write a line \`${needs}: <the gate and what a person must do>\`.`,
  },
  es: {
    phrases: ['salvo que objetes', '¿sigo', '¿quieres que', '¿lo hago'],
    reason: needs => `Sesión autónoma: toma la opción por defecto, anótala para el informe final y sigue. Para pedir un gate duro, escribe una línea \`${needs}: <el gate y lo que una persona debe hacer>\`.`,
  },
};

/** The words of the report of agents/plan-check.md, per locale, in the order of its table. */
export const PLAN_CHECK = {
  en: {
    verdict: 'Verdict',
    satisfied: 'satisfied',
    changesRequested: 'changes requested',
    steps: 'Steps',
    outOfScope: 'Out of scope',
    files: 'Files',
    tests: 'Tests',
    gates: 'Gates',
    claims: 'Claims',
    notEstablished: 'Not established',
  },
  es: {
    verdict: 'Veredicto',
    satisfied: 'satisfecho',
    changesRequested: 'cambios pedidos',
    steps: 'Pasos',
    outOfScope: 'Fuera de alcance',
    files: 'Ficheros',
    tests: 'Pruebas',
    gates: 'Gates',
    claims: 'Afirmaciones',
    notEstablished: 'No establecido',
  },
};

/** The Cycle section of method/<locale>.md, with its markers: $1 is the section. */
export const CYCLE = /<!-- cycle -->\n([\s\S]*?)<!-- \/cycle -->\n/g;

/** The marker of a principle's id in method/<locale>.md, stripped from the generated block. */
export const PRINCIPLE_ID = / ?<!-- p:([a-z0-9-]+) -->/g;
