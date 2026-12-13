// Generado por tool/generar_datos.dart a partir de /seed. No editar.
// ignore_for_file: lines_longer_than_80_chars

const cuentasJson = r'''
{
  "_comment": "Cuentas ficticias para el emulador de Firebase. Ninguna corresponde a una persona real.",
  "coach": { "uid": "coach-demo", "email": "entrenador@demo.test", "password": "demo-entrenador", "displayName": "Entrenador Demo" },
  "clients": [
    {
      "uid": "client-demo-1",
      "email": "cliente1@demo.test",
      "password": "demo-cliente",
      "displayName": "Cliente Demo Uno",
      "status": "active",
      "dailyLogs": {
        "2026-11-16": { "weightKg": 84.6, "steps": 9100 },
        "2026-11-17": { "weightKg": 84.9, "steps": 8800, "cardioMinutes": 25 },
        "2026-11-18": { "weightKg": 84.3, "steps": 10200 },
        "2026-11-19": { "steps": 7600, "cardioMinutes": 25 },
        "2026-11-20": { "weightKg": 84.1, "steps": 9900, "cardioMinutes": 25 },
        "2026-11-22": { "weightKg": 84.4, "steps": 6100 },
        "2026-11-23": { "vacation": true },
        "2026-11-24": { "vacation": true },
        "2026-11-25": { "vacation": true },
        "2026-11-26": { "vacation": true },
        "2026-11-27": { "vacation": true },
        "2026-11-28": { "vacation": true },
        "2026-11-29": { "vacation": true },
        "2026-11-30": { "weightKg": 84.8, "steps": 8400 },
        "2026-12-01": { "weightKg": 84.5, "steps": 9300, "cardioMinutes": 25 },
        "2026-12-02": { "weightKg": 84.2, "steps": 9050 },
        "2026-12-04": { "weightKg": 83.9, "steps": 11000, "cardioMinutes": 30 },
        "2026-12-07": { "weightKg": 83.8, "steps": 9600 },
        "2026-12-08": { "weightKg": 83.6, "steps": 8700, "cardioMinutes": 25 },
        "2026-12-09": { "weightKg": 83.9, "steps": 9400 }
      },
      "_sessionsComment": "Sesiones ficticias. sets: por ejercicio, series de aproximación y efectivas [kg, reps, RIR]; en unilaterales, por lado.",
      "sessions": [
        { "id": "demo-s1", "sessionId": "upper-a", "date": "2026-11-30", "sets": {
          "ua-1": { "warmup": [[40, 10]], "working": [[77.5, 8, 0], [70, 11, 0], [70, 10, 0]] },
          "ua-2": { "warmup": [[35, 10]], "working": [[60, 9, 0], [55, 12, 0], [55, 11, 0]] },
          "ua-3": { "working": [[10, 13, 0], [10, 12, 0], [10, 11, 0]] },
          "ua-4": { "working": { "left": [[40, 10, 0], [35, 13, 0]], "right": [[40, 9, 0], [35, 13, 0]] } }
        } },
        { "id": "demo-s2", "sessionId": "lower-b", "date": "2026-12-04", "sets": {
          "lb-1": { "warmup": [[60, 10]], "working": [[100, 8, 0], [80, 12, 0]] },
          "lb-2": { "working": [[45, 12, 0], [45, 11, 0], [35, 16, 0]] },
          "lb-3": { "working": [[30, 14, 0], [30, 13, 0]] }
        } },
        { "id": "demo-s3", "sessionId": "upper-a", "date": "2026-12-07", "sets": {
          "ua-1": { "warmup": [[40, 10]], "working": [[80, 7, 0], [70, 12, 0], [70, 10, 0]] },
          "ua-2": { "warmup": [[35, 10]], "working": [[60, 10, 0], [57.5, 11, 0], [55, 12, 0]] }
        } }
      ],
      "checkIns": {
        "2026-11-16": {
          "status": "reviewed", "blockWeek": 1, "sleepHours": 7,
          "answers": { "soreness": "Moderadas", "motivation": "Alta", "performance": "Alto", "fatigue": "Bastante", "stress": "Medio", "hunger": "Nada", "sleepQuality": "Decente" },
          "satisfaction": "Muy contento", "comments": "Semana de adaptación, agujetas los primeros días."
        },
        "2026-11-30": {
          "status": "submitted", "blockWeek": 3, "sleepHours": 6.5,
          "answers": { "soreness": "Livianas", "motivation": "Media", "performance": "Decente", "fatigue": "Poca", "stress": "Alto", "hunger": "Tolerable", "sleepQuality": "Mala" },
          "satisfaction": "Contento", "comments": "Vuelta de vacaciones, cuesta retomar el ritmo de sueño."
        }
      },
      "feedback": {
        "2026-11-16": { "message": "Buen arranque. Mantén las cargas y prioriza dormir 7 h." }
      }
    },
    {
      "uid": "client-demo-2",
      "email": "cliente2@demo.test",
      "password": "demo-cliente",
      "displayName": "Cliente Demo Dos",
      "status": "invited"
    }
  ]
}
''';

const rutinaJson = r'''
{
  "title": "Bloque demo 1",
  "startDate": "2026-11-16",
  "objective": "Recomposición corporal",
  "goals": [
    "Ganar fuerza en los básicos de pierna",
    "Mejorar la amplitud de espalda",
    "Mantener el hombro sin molestias"
  ],
  "schedule": { "1": "upper-a", "2": "lower-a", "3": null, "4": "upper-b", "5": "lower-b", "6": null, "7": null },
  "cardio": { "minutesPerSession": 25, "sessionsPerWeek": 4 },
  "dailyStepsTarget": 9000,
  "guidance": [
    { "title": "Volumen", "body": "Empezamos con el volumen mínimo efectivo y lo ajustamos según tu recuperación." },
    { "title": "Rangos de repeticiones", "body": "Llega al fallo técnico dentro del rango. Cuando completes el máximo del rango con buena técnica, sube la carga." },
    { "title": "Series de aproximación", "body": "Reduce las repeticiones a medida que te acercas a la carga de trabajo. Sirven para preparar, no para cansar." },
    { "title": "Descansos", "body": "Respeta los descansos pautados. Si la siguiente serie se resiente mucho, descansa un poco más." }
  ],
  "sessions": [
    {
      "id": "upper-a",
      "name": "Torso A",
      "exercises": [
        { "id": "ua-1", "order": "A", "name": "Press inclinado en máquina", "warmupSets": { "min": 2, "max": 3 },
          "workingSets": [ { "count": 1, "reps": { "min": 6, "max": 9 } }, { "count": 2, "reps": { "min": 9, "max": 12 } } ],
          "rest": { "seconds": 180 }, "intensity": [ { "rir": 0, "fromWeek": 1 } ], "loadUnit": "machine",
          "notes": "Excéntrica controlada. Si el hombro molesta, acorta el recorrido." },
        { "id": "ua-2", "order": "B", "name": "Remo con apoyo en pecho", "variant": "agarre neutro", "warmupSets": { "min": 1, "max": 2 },
          "workingSets": [ { "count": 1, "reps": { "min": 8, "max": 10 } }, { "count": 2, "reps": { "min": 10, "max": 14 } } ],
          "rest": { "seconds": 150 }, "intensity": [ { "rir": 0, "fromWeek": 1 } ], "loadUnit": "machine",
          "notes": "Pecho pegado al apoyo; tira con los codos." },
        { "id": "ua-3", "order": "C", "name": "Elevación lateral con mancuerna", "warmupSets": { "min": 1, "max": 2 },
          "workingSets": [ { "count": 3, "reps": { "min": 10, "max": 15 } } ],
          "rest": { "seconds": 90 }, "intensity": [ { "rir": 0, "fromWeek": 1 } ], "loadUnit": "perDumbbell",
          "notes": "Escápulas abajo durante todo el recorrido." },
        { "id": "ua-4", "order": "D", "name": "Jalón unilateral", "warmupSets": { "min": 1, "max": 2 },
          "workingSets": [ { "count": 1, "reps": { "min": 8, "max": 12 } }, { "count": 1, "reps": { "min": 12, "max": 15 } } ],
          "rest": { "seconds": 60, "betweenSides": true }, "intensity": [ { "rir": 0, "fromWeek": 1 } ], "loadUnit": "machine",
          "unilateral": true, "notes": "Estira completo arriba." }
      ]
    },
    {
      "id": "lower-a",
      "name": "Pierna A",
      "exercises": [
        { "id": "la-1", "order": "A", "name": "Sentadilla hack", "warmupSets": { "min": 2, "max": 3 },
          "workingSets": [ { "count": 1, "reps": { "min": 6, "max": 8 } }, { "count": 2, "reps": { "min": 8, "max": 10 } } ],
          "rest": { "seconds": 180 }, "intensity": [ { "rir": 1, "fromWeek": 1 }, { "rir": 0, "fromWeek": 3 } ], "loadUnit": "machine",
          "notes": "Ejercicio nuevo: 1 RIR las dos primeras semanas para afianzar la técnica." },
        { "id": "la-2", "order": "B", "name": "Curl femoral sentado", "warmupSets": { "min": 1, "max": 2 },
          "workingSets": [ { "count": 3, "reps": { "min": 10, "max": 14 } } ],
          "rest": { "seconds": 120 }, "intensity": [ { "rir": 0, "fromWeek": 1 } ], "loadUnit": "machine",
          "notes": "Cadera pegada al asiento." },
        { "id": "la-3", "order": "C", "name": "Peso muerto rumano", "variant": "mancuernas", "warmupSets": { "min": 2, "max": 3 },
          "workingSets": [ { "count": 2, "reps": { "min": 8, "max": 12 } } ],
          "rest": { "label": "El que necesites" }, "intensity": [ { "rir": 1, "fromWeek": 1 }, { "rir": 0, "fromWeek": 3 } ],
          "loadUnit": "perDumbbell", "notes": "Baja solo mientras mantengas la zona lumbar neutra." },
        { "id": "la-4", "order": "D", "name": "Crunch en polea", "warmupSets": { "min": 0, "max": 1 },
          "workingSets": [ { "count": 2, "reps": { "min": 10, "max": 15 } } ],
          "rest": { "seconds": 90 }, "intensity": [ { "rir": 0, "fromWeek": 1 } ], "loadUnit": "machine", "notes": "Acerca las costillas a la pelvis sin tirar de la cuerda con los brazos." }
      ]
    },
    {
      "id": "upper-b",
      "name": "Torso B",
      "exercises": [
        { "id": "ub-1", "order": "A", "name": "Press plano en máquina", "warmupSets": { "min": 2, "max": 3 },
          "workingSets": [ { "count": 1, "reps": { "min": 6, "max": 9 } }, { "count": 2, "reps": { "min": 9, "max": 12 } } ],
          "rest": { "seconds": 180 }, "intensity": [ { "rir": 0, "fromWeek": 1 } ], "loadUnit": "machine", "notes": "Mantén los pies firmes y vuelve al inicio con control." },
        { "id": "ub-2", "order": "B", "name": "Jalón al pecho", "warmupSets": { "min": 1, "max": 2 },
          "workingSets": [ { "count": 1, "reps": { "min": 8, "max": 12 } }, { "count": 2, "reps": { "min": 12, "max": 15 } } ],
          "rest": { "seconds": 150 }, "intensity": [ { "rir": 0, "fromWeek": 1 } ], "loadUnit": "machine", "notes": "Lleva los codos hacia abajo sin balancear el tronco." },
        { "id": "ub-3", "order": "C", "name": "Curl de bíceps en polea", "warmupSets": { "min": 1, "max": 2 },
          "workingSets": [ { "count": 3, "reps": { "min": 8, "max": 12 } } ],
          "rest": { "seconds": 60, "betweenSides": true }, "intensity": [ { "rir": 0, "fromWeek": 1 } ], "loadUnit": "machine",
          "unilateral": true, "notes": "Mantén el codo quieto y extiende el brazo despacio." }
      ]
    },
    {
      "id": "lower-b",
      "name": "Pierna B",
      "exercises": [
        { "id": "lb-1", "order": "A", "name": "Hip thrust", "warmupSets": { "min": 1, "max": 2 },
          "workingSets": [ { "count": 1, "reps": { "min": 7, "max": 9 } }, { "count": 1, "reps": { "min": 10, "max": 14 } } ],
          "rest": { "seconds": 180 }, "intensity": [ { "rir": 0, "fromWeek": 1 } ], "loadUnit": "total", "notes": "Haz una pausa arriba y baja sin arquear la espalda." },
        { "id": "lb-2", "order": "B", "name": "Extensión de cuádriceps", "warmupSets": { "min": 1, "max": 2 },
          "workingSets": [ { "count": 2, "reps": { "min": 10, "max": 14 } }, { "count": 1, "reps": { "min": 14, "max": 18 } } ],
          "rest": { "seconds": 120 }, "intensity": [ { "rir": 0, "fromWeek": 1 } ], "loadUnit": "machine", "notes": "Controla la vuelta y evita el impulso al extender la pierna." },
        { "id": "lb-3", "order": "C", "name": "Crunch en polea", "warmupSets": { "min": 0, "max": 1 },
          "workingSets": [ { "count": 2, "reps": { "min": 10, "max": 15 } } ],
          "rest": { "seconds": 90 }, "intensity": [ { "rir": 0, "fromWeek": 1 } ], "loadUnit": "machine", "notes": "Suelta el aire al flexionar y vuelve despacio a la posición inicial." }
      ]
    }
  ]
}
''';

const dietaJson = r'''
{
  "title": "Dieta demo",
  "phase": "Definición",
  "waterLiters": 3.5,
  "saltGrams": 6,
  "recommendations": [
    "Deja unas 3 horas entre comidas.",
    "Mastica bien y come sin prisa.",
    "Prioriza alimentos de un solo ingrediente.",
    "Rota las fuentes de proteína a lo largo de la semana.",
    "Toma al menos 200 g de verdura al día."
  ],
  "training": {
    "kcal": 2300,
    "macros": { "protein": 160, "fat": 70, "carbs": 250 },
    "supplements": [
      { "moment": "fasting", "text": "5 g de glutamina" },
      { "moment": "breakfast", "text": "1 multivitamínico + 1 g de omega 3" },
      { "moment": "intraWorkout", "text": "10 g de EAA + 5 g de creatina" }
    ],
    "meals": [
      { "id": "t1", "name": "Comida 1", "label": "Pre", "groups": [
        { "options": [ { "name": "copos de avena", "quantity": 70 }, { "name": "crema de arroz", "quantity": 70 } ] },
        { "options": [ { "name": "proteína de suero", "quantity": 35 } ] },
        { "options": [ { "name": "plátano", "quantity": 100 } ] }
      ] },
      { "id": "t2", "name": "Comida 2", "label": "Post", "groups": [
        { "options": [ { "name": "pechuga de pollo", "quantity": 140 }, { "name": "pescado blanco", "quantity": 170 } ] },
        { "options": [ { "name": "arroz", "quantity": 80 }, { "name": "pasta", "quantity": 85 }, { "name": "boniato", "quantity": 300 } ] },
        { "options": [ { "name": "aceite de oliva", "quantity": 5 } ] }
      ] },
      { "id": "t3", "name": "Comida 3", "groups": [
        { "options": [ { "name": "claras de huevo", "quantity": 150 }, { "name": "atún natural", "quantity": 70 } ] },
        { "options": [ { "name": "huevos", "quantity": 2, "unit": "ud" } ] },
        { "options": [ { "name": "pan integral", "quantity": 70 } ] },
        { "options": [ { "name": "frutos rojos", "quantity": 100 }, { "name": "manzana", "quantity": 120 } ] }
      ] },
      { "id": "t4", "name": "Comida 4", "groups": [
        { "options": [ { "name": "yogur griego 0 %", "quantity": 200 } ] },
        { "options": [ { "name": "nueces", "quantity": 15 } ] },
        { "options": [ { "name": "verduras", "quantity": 100 } ], "optional": true, "note": "Si quieres, añade verdura a esta comida." }
      ] },
      { "id": "t5", "name": "Comida 5", "groups": [
        { "options": [ { "name": "salmón", "quantity": 120 }, { "name": "ternera magra", "quantity": 130 } ] },
        { "options": [ { "name": "patata", "quantity": 200 }, { "name": "boniato", "quantity": 170 } ] },
        { "options": [ { "name": "verduras", "quantity": 150 } ] },
        { "options": [ { "name": "chocolate negro 85 %", "quantity": 15 } ] }
      ] }
    ]
  },
  "rest": {
    "kcal": 2050,
    "macros": { "protein": 160, "fat": 70, "carbs": 190 },
    "supplements": [
      { "moment": "fasting", "text": "5 g de glutamina + 5 g de creatina" },
      { "moment": "breakfast", "text": "1 multivitamínico + 1 g de omega 3" }
    ],
    "meals": [
      { "id": "r1", "name": "Comida 1", "groups": [
        { "options": [ { "name": "claras de huevo", "quantity": 150 } ] },
        { "options": [ { "name": "huevos", "quantity": 2, "unit": "ud" } ] },
        { "options": [ { "name": "copos de avena", "quantity": 50 }, { "name": "pan integral", "quantity": 70 } ] }
      ] },
      { "id": "r2", "name": "Comida 2", "groups": [
        { "options": [ { "name": "queso fresco batido", "quantity": 200 }, { "name": "yogur proteico", "quantity": 200 } ] },
        { "options": [ { "name": "frutos rojos", "quantity": 100 } ] }
      ] },
      { "id": "r3", "name": "Comida 3", "groups": [
        { "options": [ { "name": "arroz", "quantity": 65 }, { "name": "pasta", "quantity": 70 } ] },
        { "options": [ { "name": "lomo de cerdo", "quantity": 120 }, { "name": "pechuga de pavo", "quantity": 140 } ] },
        { "options": [ { "name": "verduras" } ] }
      ] },
      { "id": "r4", "name": "Comida 4", "groups": [
        { "options": [ { "name": "tortitas de arroz", "quantity": 30 } ] },
        { "options": [ { "name": "pechuga de pavo en lonchas", "quantity": 80 } ] }
      ] },
      { "id": "r5", "name": "Comida 5", "groups": [
        { "options": [ { "name": "pescado blanco", "quantity": 180 } ] },
        { "options": [ { "name": "patata", "quantity": 170 } ] },
        { "options": [ { "name": "aceite de oliva", "quantity": 5 } ] },
        { "options": [ { "name": "verduras", "quantity": 100 } ] }
      ] }
    ]
  }
}
''';
