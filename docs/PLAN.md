# Una app para tu entrenador y sus clientes

Una app instalable para clientes en iPhone y Android y un panel privado para el entrenador en su ordenador. Ambos trabajan sobre los mismos planes y registros.

### Qué puede hacer cada cuenta

| Acción | Cliente | Entrenador |
|---|---|---|
| **Consultar rutina y dieta** | Ve su plan vigente, la sesión que le toca hoy y sus indicaciones. | Ve el historial de planes de sus clientes. |
| **Editar y publicar planes** | Consulta el plan asignado. | Edita rutina, calendario semanal y dieta por cliente y publica cambios. |
| **Registrar el progreso** | Introduce sus cargas, peso diario, pasos, cardio y control semanal. | Consulta los registros de sus clientes y responde a sus controles. |
| **Gestionar accesos** | Activa su cuenta y recupera su contraseña. | Da de alta, invita y desactiva clientes. |

> **El circuito que tiene que funcionar.** El entrenador publica el plan desde su ordenador. El cliente abre la app instalada, consulta la pauta del día, registra sus cargas y envía el control semanal. El entrenador recibe esos datos en la ficha del cliente y publica los ajustes desde el mismo panel.

### Formato de lanzamiento

**Clientes.** Instalan la app desde App Store o Google Play con el enlace que reciben en la invitación. Cada cliente activa su cuenta y entra con su correo y contraseña. Si Apple no acepta una ficha pública para una app que solo usan clientes invitados, se solicita la distribución no listada de App Store.

**Entrenador.** Abre el panel privado en el navegador de su ordenador. Desde ahí gestiona todas las fichas y controla qué cambios se publican en la app de cada cliente.

## La app del cliente

Cuatro accesos en el móvil. El cliente consulta el plan que le ha publicado su entrenador y registra lo que hace.

| Pantalla | Qué muestra y qué permite registrar |
|---|---|
| **Hoy** | La sesión que toca según el calendario semanal del plan (por ejemplo, lunes Upper 1 y miércoles descanso), la pestaña de dieta de ese día, la fecha de la última actualización y el estado del control. Accesos rápidos a entrenar, anotar el peso y registrar pasos y cardio. |
| **Entreno** | Orden, series de aproximación y efectivas, rangos, RIR pautado, descansos y notas. Guardar kg y repeticiones por serie y, si procede, RIR real y datos por lado. Las indicaciones generales del programa (volumen, rangos, aproximación y descansos) se consultan desde la sesión. |
| **Dieta** | Pestañas de entreno y descanso, comidas, alternativas, gramos, macros e indicaciones. Suplementación por momento del día, agua, sal y recomendaciones. Visualizar ambas pestañas deja intacta la pauta asignada. |
| **Progreso** | Añadir o corregir un pesaje por fecha, marcar días o semanas de vacaciones, consultar media e historial y completar el control semanal. Ver el historial de cargas y el feedback del entrenador. |

### Un ejemplo con tu rutina

En **Upper 1**, el press inclinado en máquina muestra 6-9 repeticiones en la primera serie efectiva y 9-12 en las otras dos. Si venías de **60 kg × 8** y hoy anotas **60 kg × 9**, el historial refleja una repetición más a la misma carga. Los kilos son ilustrativos.

La comparación se hace entre el mismo ejercicio, variante, lado y tipo de serie, aunque el ejercicio aparezca en dos sesiones distintas de la semana. Distinguir kg totales, por mancuerna y de máquina. Conservar la pauta de una sesión empezada aunque el entrenador publique un cambio durante el entreno.

### Una ficha nutricional consultable

Tu PDF tiene cinco comidas para entreno y cinco para descanso, con sus respectivas 2.433 y 2.193 kcal declaradas. La app muestra cada alternativa con su cantidad. Por ejemplo, 80 g de arroz, 85 g de pasta o 305 g de boniato son alternativas de un mismo grupo. La suplementación también depende del día: en descanso la creatina pasa a tomarse en ayunas.

> **Guardado durante el entreno.** La serie se guarda al confirmar. Si se corta la conexión, queda pendiente en el dispositivo. Si cierras y vuelves a abrir la app puedes retomar la sesión y sincronizar al recuperar la red. La app distingue el registro pendiente del que ya recibió el servidor.

## Control semanal y peso diario

El formulario toma como referencia las columnas de tu hoja de revisiones y las lleva a una pantalla que se puede completar desde el móvil.

| Campos de la hoja | Formato propuesto en la app |
|---|---|
| **Agujetas y fatiga** | Selección por campo. Agujetas: livianas, moderadas o elevadas. Fatiga: poca o bastante. |
| **Motivación, rendimiento, estrés y hambre** | Cuatro selecciones independientes. Motivación: baja, media, alta o muy alta. Rendimiento: malo, decente o alto. Estrés: bajo, medio, alto o muy alto. Hambre: nada o tolerable. |
| **Horas y calidad del sueño** | Horas como número y calidad como selección: mala, decente o buena. |
| **Pasos y cardio** | Media diaria de pasos y sesiones de cardio de la semana, junto a lo pautado en el plan (por ejemplo, 10.000 pasos y 30′ × 5 días). |
| **Satisfacción con el servicio** | Campo de texto breve para conservar el mismo tipo de respuesta que en la hoja. |
| **Comentarios** | Texto libre para contar cómo ha ido la semana. |

### Pasos diarios

En Hoy, el cliente puede conectar Salud de Apple o Health Connect y comprobar
cuántos pasos le faltan para su objetivo. Al entrar o volver a la app se
actualizan los últimos siete días. El cliente puede desconectar o corregir
un día en Progreso. El entrenador ve la media semanal y cuántos días con
registro alcanzaron la pauta actual. La demo simula paseos de 500 pasos.

### Fotos de progreso

Cada control admite hasta cuatro fotos opcionales, una por pose (frente, perfil, espalda y otra). El cliente puede tomarlas con la cámara o elegirlas de la galería. Puede añadirlas, sustituirlas o quitarlas hasta que el entrenador marque el control como revisado. El entrenador las ve en la ficha del cliente y puede compararlas con las de otra semana, lado a lado y por pose.

### Del peso diario a la media semanal

Una casilla por día, de lunes a domingo, con kg y coma decimal. Guardar un único valor por cliente y fecha local. La media se calcula solo con entradas válidas, se muestra a un decimal e indica cuántos días se pesó el cliente. Si no hay entradas, se muestra «Sin datos». Un día o una semana se puede marcar como vacaciones: no cuenta en la media y la semana muestra «Vacaciones».

### Enviar y revisar

Un control por semana. El cliente puede corregirlo hasta que el entrenador lo marque como revisado. Si la semana termina sin control, queda como «No enviado» y aparece en los pendientes del entrenador. La ficha muestra fecha, semana del bloque, respuestas, media de peso, pasos, cardio y sesiones completadas. El feedback del entrenador se publica por separado y el cliente puede consultarlo.

*El catálogo de opciones sale de las respuestas registradas en tu hoja de revisiones. El entrenador lo confirma, y puede ampliarlo, durante la carga inicial.*

## El entrenador en su ordenador

El panel se abre en el navegador del ordenador. El entrenador puede buscar clientes, revisar controles pendientes y editar comidas o ejercicios con teclado y ratón.

| Vista | Qué puede hacer el entrenador |
|---|---|
| **Clientes** | Buscar, invitar y archivar clientes. Ver quién tiene un control pendiente o no enviado y cuándo recibió su última pauta. |
| **Rutina del cliente** | Editar el orden, ejercicios, series, rangos, RIR, descansos e indicaciones. Asignar sesiones a los días de la semana, fijar la pauta de cardio y pasos y redactar las indicaciones generales del programa. Aplicar pautas distintas por semana del bloque. |
| **Dieta del cliente** | Editar comidas, alimentos, cantidades, equivalencias, macros y pautas de entreno o descanso. Suplementación, agua, sal y recomendaciones. Previsualizar el resultado tal como aparecerá en el móvil. |
| **Seguimiento** | Ver pesajes, media semanal, pasos, cardio, sesiones y controles. Responder al cliente y marcar el control como revisado. Exportar los registros de la ficha en CSV. |

### Publicar un ajuste

Elegir cliente, duplicar su plan vigente como borrador, cambiar lo que toque y previsualizar cómo quedará en el móvil. Al publicar se guarda autor, fecha y versión. La actualización aparece en la app de ese cliente al sincronizarse. Dieta y rutina se publican por separado.

Para preparar el plan inicial de otra persona, el entrenador puede hacer una copia de la estructura de dieta o rutina. La copia incluye la pauta editable. Las respuestas, los pesajes y las sesiones quedan en la ficha original. Una edición se aplica únicamente a la persona seleccionada.

> **Pruebas con datos ficticios.** El desarrollo y la beta usan una rutina, una dieta y un historial de controles inventados que reproducen el formato de tus documentos. Los datos reales de clientes solo se cargan en el piloto, cuando esté definido el tratamiento de datos (página 5). Antes de cargar tu rutina real, confirmar con el entrenador la diferencia entre los ejercicios en belt squat de la introducción y la búlgara en multipower y el rumano con mancuernas que figuran en las tablas.

## Cuentas, permisos y datos

Flutter para la app de iOS y Android y Flutter Web para el panel privado de escritorio. Firebase Authentication y Firestore conectan las dos interfaces. Desarrollo y producción usan proyectos de Firebase separados.

### Alta mediante invitación

El entrenador introduce el correo y el sistema crea la cuenta vinculada. El cliente recibe un enlace de activación, verifica su correo y fija la contraseña que usará en la app. El enlace caduca y se puede reenviar. La recuperación de contraseña va por correo. Dar de baja un cliente revoca su acceso y deja sus registros disponibles según la política acordada.

### Permisos que se prueban desde el servidor

La cuenta cliente solo lee su propio plan y registra sus series, peso, pasos y control. Solo el entrenador de la cuenta puede publicar sus planes y responder a sus controles. Las reglas validan propietario, relación activa y campos autorizados en cada operación. La gestión de cuentas se ejecuta en servidor con verificación del rol.

| Datos | Cómo se organizan |
|---|---|
| **Cuenta y ficha** | Identificador y rol, vínculo entrenador-cliente, estado y zona horaria. El rol y el vínculo se asignan desde el servidor. |
| **Planes publicados** | Rutinas con calendario semanal, pauta de cardio y pasos e indicaciones generales. Dietas con suplementación y recomendaciones. Borradores y versiones anteriores, con publicación y versión activa confirmadas juntas. |
| **Registros** | Sesión asociada a una versión del plan, ID estable por serie para reintentos, peso por fecha con marca de vacaciones, pasos y cardio y un control por semana. |

### Puesta en producción

Todas las pruebas usan datos ficticios, en el proyecto de Firebase de desarrollo. Los controles contienen datos de salud (peso, lesiones, sueño, estrés): antes del piloto real, recoger el consentimiento explícito de cada cliente y definir acceso de soporte, copias, exportación y borrado de cuenta y datos. Incluir en la app un acceso para solicitar el borrado. Determinar quién administra el servicio, quién decide cómo se tratan los datos de los clientes y si el mantenimiento implica un encargo de tratamiento.

Las fotos del cuerpo son datos especialmente delicados. Antes del piloto, el consentimiento explícito debe mencionar las fotos de progreso. Las fotos se borran junto con la cuenta y se consultan mediante acceso autenticado, sin enlaces públicos.

*Referencias: acceso con correo y contraseña · permisos de Firestore · AEPD y roles de tratamiento.*

## Desarrollo y propuesta de venta

Estimación de 6 semanas y 120-170 horas para el desarrollo, la beta y el envío a revisión. Las cuentas de desarrollador de Apple y Google ya están abiertas; el plazo de publicación depende de las revisiones de las tiendas.

| Semana | Trabajo | Entrega |
|---|---|---|
| **1** · 17-23 h | Diseñar la app y el panel. Configurar el proyecto, permisos e invitaciones. Preparar los datos ficticios de prueba. | Inicio de sesión y acceso según el perfil. |
| **2** · 21-31 h | Crear el panel de ordenador y sus editores de rutina (con calendario semanal e indicaciones generales) y de dieta (con suplementación y recomendaciones). | Publicar un plan distinto por cliente. |
| **3** · 24-34 h | Construir la app cliente: sesión del día, cargas, pesajes, pasos, cardio y guardado sin conexión. | Entrenos y pesajes desde la app. |
| **4** · 26-37 h | Implementar control semanal con sus estados, fotos de progreso, semanas de vacaciones, respuestas del entrenador, gráficas y exportación. | Seguimiento entre app y panel. |
| **5** · 18-25 h | Probar iPhone, Android y ordenador. Validar accesos, guardado sin red y publicación. | Beta con el entrenador y dos clientes, con datos ficticios. |
| **6** · 14-20 h | Corregir la beta, preparar firma, capturas, fichas de privacidad y accesos de revisión. | Envío a App Store y Google Play. |

### Pruebas que condicionan la entrega

Comprobar el aislamiento de clientes, la activación de cuentas, la publicación del panel a la app y la recuperación de una sesión sin red. Una semana sin pesajes muestra «Sin datos» en la media; una semana de vacaciones no cuenta en la media; un control no enviado aparece como pendiente en el panel.

Las pruebas de fotos usan únicamente imágenes inventadas y generadas por código.

### Distribución y venta

Distribuir la beta mediante TestFlight y pruebas cerradas de Google Play. Si la cuenta de Google Play es personal y reciente, Google exige una prueba cerrada con un mínimo de probadores durante 14 días seguidos antes de publicar (12 probadores según los requisitos vigentes al redactar este plan): reclutarlos en la semana 5 o la salida a producción se retrasa unas dos semanas.

**Precio cerrado por puesta en marcha** con su marca, carga inicial y formación. Acordar aparte mantenimiento, alojamiento y titularidad del código y de las cuentas de publicación.

*Documentos de partida: rutina y dieta actuales de Cristian y «Revisiones Cristian Pérez», páginas 1 y 3. Solo definen el formato; no se usan como datos de prueba.*
