# Camunda 7 + Node.js: cobrar cartão de crédito 💳

Tutorial prático baseado no quick start oficial do Camunda 7
([Service Task](https://docs.camunda.org/get-started/quick-start/service-task/)).

O exemplo é um processo BPMN com uma tarefa de serviço, **Charge Credit Card**, que um
worker em Node.js executa:

```
(o) Payment Retrieval Requested  ──►  [ Charge Credit Card ]  ──►  (◎) Payment Received
                                        topic: charge-card
                                        executada pelo worker Node
```

**Como funciona:** o Camunda controla o fluxo. Quando a instância chega na tarefa
`charge-card`, ele cria uma *external task*. O worker Node consulta o Camunda por long
polling, pega a tarefa, executa e avisa que terminou. Aí o processo segue até o fim.

---

## Estrutura do projeto

```
.
├── docker-compose.yml          # sobe o Camunda 7 Run
├── camunda/Dockerfile          # monta a imagem do Camunda 7 Run (veja a nota abaixo)
├── payment.bpmn                # o processo (pode abrir e editar no Camunda Modeler)
├── charge-card-worker/
│   ├── package.json            # "type": "module"
│   └── worker.js               # assina o tópico charge-card
└── scripts/
    ├── deploy.sh               # faz o deploy do payment.bpmn via REST
    └── start-instance.sh       # inicia uma instância do processo
```

## Pré-requisitos

- **Node.js 16+** (testado com o Node 24)
- **Docker** com o Docker Compose (ou **Java 17+** para rodar sem Docker)
- *(opcional)* **Camunda Modeler**, para desenhar e ver o diagrama

> ⚠️ **Diferenças em relação ao tutorial oficial**
>
> 1. **Imagem Docker:** a imagem `camunda/camunda-bpm-platform` **não está mais no Docker
>    Hub** (o Camunda 7 Community chegou ao fim de vida). Por isso o
>    [camunda/Dockerfile](camunda/Dockerfile) baixa a distribuição oficial **Camunda 7.24 Run**
>    e monta uma imagem local.
> 2. **Porta 8081:** este projeto usa `http://localhost:8081` porque a 8080 já estava ocupada
>    nesta máquina. Para usar outra porta: `CAMUNDA_PORT=8080 docker compose up -d` e
>    `CAMUNDA_URL=http://localhost:8080/engine-rest` no worker e nos scripts.
> 3. **History TTL:** desde o Camunda 7.20, o processo precisa de `historyTimeToLive`,
>    senão o deploy falha com `ENGINE-12018`. O `payment.bpmn` já vem com `180` dias.

---

## Passo 0: prepare a máquina 🧰

Faça isto uma vez só. Os comandos são para Ubuntu/Debian. Em outros sistemas, use os
instaladores dos links.

**Node.js** (https://nodejs.org):

```bash
curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash -
sudo apt-get install -y nodejs
```

**Docker** (https://docs.docker.com/engine/install/):

```bash
curl -fsSL https://get.docker.com | sudo sh
sudo usermod -aG docker $USER    # depois saia e entre de novo na sessão
```

**Confira as versões:**

```bash
node -v              # v16 ou mais novo
docker -v
docker compose version
```

**Entre na pasta do projeto** (onde está este README):

```bash
cd "BPMN Diagram Camunda"
```

## Passo 1: suba o Camunda 🐳

```bash
docker compose up -d --build
```

A primeira execução baixa uns 90 MB. Espere a API responder:

```bash
curl http://localhost:8081/engine-rest/engine
# [{"name":"default"}]
```

Depois abra http://localhost:8081/ (usuário **demo**, senha **demo**).

<details>
<summary>Sem Docker (Java 17+)</summary>

Baixe a distribuição Run, descompacte e execute:

```bash
curl -LO https://downloads.camunda.cloud/release/camunda-bpm/run/7.24/camunda-bpm-run-7.24.0.tar.gz
mkdir camunda-run && tar xzf camunda-bpm-run-7.24.0.tar.gz -C camunda-run
./camunda-run/start.sh        # no Windows: start.bat
```

Nesse caso o Camunda fica em `http://localhost:8080`. Ajuste o `CAMUNDA_URL`.
</details>

## Passo 2: instale o Camunda Modeler ✏️ *(opcional)*

Baixe em https://camunda.com/download/modeler/, descompacte e execute. É o editor onde você
desenha o BPMN. O arquivo [payment.bpmn](payment.bpmn) deste repositório já está pronto,
então o Modeler serve para visualizar e editar.

## Passo 3: desenhe o processo 🗺️

Se quiser desenhar do zero no Modeler: *File > New File > BPMN Diagram (Camunda 7)*.
Depois modele:

1. um **evento de início** chamado "Payment Retrieval Requested";
2. uma **tarefa de serviço** (ícone de engrenagem) chamada "Charge Credit Card";
3. um **evento de fim** chamado "Payment Received".

## Passo 4: configure a tarefa para o Node 🔗

1. Selecione a tarefa **Charge Credit Card**. No painel de propriedades, em
   *Implementation*, escolha **External** e em *Topic* escreva **`charge-card`**.
2. Clique no espaço vazio do diagrama (seleciona o processo):
   - **Id:** `payment-retrieval`
   - marque **Executable**
   - em *History cleanup*, defina **Time to live** como `180`
3. Salve como `payment.bpmn`.

No XML, isso fica assim:

```xml
<bpmn:process id="payment-retrieval" isExecutable="true" camunda:historyTimeToLive="180">
  ...
  <bpmn:serviceTask id="Task_ChargeCard" name="Charge Credit Card"
                    camunda:type="external" camunda:topic="charge-card">
```

## Passo 5: crie o worker em Node.js 🧩

Já está pronto em [charge-card-worker/](charge-card-worker/). Do zero, seria assim:

```bash
mkdir charge-card-worker && cd charge-card-worker
npm init -y
npm pkg set type=module          # usa ES modules (import/export)
npm install camunda-external-task-client-js
```

[charge-card-worker/worker.js](charge-card-worker/worker.js):

```js
import { Client, logger } from 'camunda-external-task-client-js';

const baseUrl = process.env.CAMUNDA_URL ?? 'http://localhost:8081/engine-rest';

const client = new Client({
  baseUrl,
  asyncResponseTimeout: 10000, // long polling: espera até 10s por tarefas novas
  use: logger,
});

client.subscribe('charge-card', async ({ task, taskService }) => {
  const amount = task.variables.get('amount');
  const item = task.variables.get('item');

  console.log(`💳 Cobrando R$ ${amount} pelo item ${item}`);

  await taskService.complete(task);
});
```

Instale e rode. **Deixe este terminal aberto:**

```bash
cd charge-card-worker
npm install
npm start
# ✓ subscribed to topic charge-card
```

## Passo 6: faça o deploy do processo 📤

**Pelo Modeler:** clique no ícone de foguete (*Deploy*), dê o nome "Payment Retrieval" e
informe o endpoint `http://localhost:8081/engine-rest`. Deve aparecer uma mensagem de sucesso.

**Pelo terminal** (em outro terminal):

```bash
./scripts/deploy.sh
```

Para conferir, abra o Cockpit em http://localhost:8081/camunda/app/cockpit/ (demo / demo) e
veja o processo em *Processes*.

## Passo 7: inicie uma instância ▶️

```bash
./scripts/start-instance.sh 555 item-xyz
```

Isso equivale a:

```bash
curl -X POST http://localhost:8081/engine-rest/process-definition/key/payment-retrieval/start \
  -H "Content-Type: application/json" \
  -d '{"variables":{"amount":{"value":555,"type":"Integer"},"item":{"value":"item-xyz","type":"String"}}}'
```

## Passo 8: veja funcionando ✅

No terminal do worker deve aparecer:

```
💳 Cobrando R$ 555 pelo item item-xyz
✓ completed task 4dfcf69e-...
```

Para confirmar que a instância terminou:

```bash
curl -s "http://localhost:8081/engine-rest/history/process-instance?processDefinitionKey=payment-retrieval" \
  | grep -o '"state":"[A-Z_]*"'
# "state":"COMPLETED"
```

No Cockpit, em *History*, a instância aparece como concluída.

## Passo 9: explore a interface web 🖥️

Abra http://localhost:8081/ e entre com **demo** / **demo**. A página de boas-vindas
(`/camunda/app/welcome/default/`) mostra três aplicativos:

| App | Para que serve |
|---|---|
| **Cockpit** | Monitorar processos: definições publicadas, instâncias em andamento, histórico e erros |
| **Tasklist** | Fazer tarefas humanas (*user tasks*). Este exemplo não tem nenhuma, então ela fica vazia |
| **Admin** | Gerenciar usuários, grupos e permissões |

### Veja o processo no Cockpit

1. Clique em **Cockpit**.
2. No menu do topo, entre em **Processes**. Deve aparecer o **Payment Retrieval**
   (`payment-retrieval`).
3. Clique nele para ver o diagrama. O número sobre cada elemento mostra quantas instâncias
   estão paradas ali.

### Veja uma instância esperando o worker

Este teste mostra a ideia central: o Camunda guarda o estado, e o Node só trabalha quando
busca a tarefa.

1. **Pare o worker** (Ctrl+C no terminal dele).
2. Dispare uma instância:
   ```bash
   ./scripts/start-instance.sh 100 teclado
   ```
3. Atualize o Cockpit. A tarefa **Charge Credit Card** mostra **1**: a instância está parada
   esperando alguém buscar a tarefa `charge-card`. Clique na instância para ver as variáveis
   `amount` e `item`.
4. Suba o worker de novo:
   ```bash
   cd charge-card-worker && npm start
   ```
   Ele pega a tarefa pendente na hora e imprime `💳 Cobrando R$ 100 pelo item teclado`.
5. Atualize o Cockpit. O contador volta a zero e a instância passa a aparecer como concluída
   no histórico.

---

## Resumo rápido

```bash
docker compose up -d --build                  # 1. Camunda
(cd charge-card-worker && npm install && npm start)   # 2. worker (deixe aberto)
./scripts/deploy.sh                           # 3. deploy (outro terminal)
./scripts/start-instance.sh 555 item-xyz      # 4. dispara o processo
```

## Problemas comuns

| Sintoma | Causa / solução |
|---|---|
| `pull access denied for camunda/camunda-bpm-platform` | A imagem saiu do Docker Hub. Use `docker compose up -d --build` deste repositório. |
| `ENGINE-12018 History Time To Live (TTL) cannot be null` | Falta `camunda:historyTimeToLive` no processo (Passo 4). |
| `No matching process definition with key: payment-retrieval` | O deploy não foi feito ou falhou. Rode `./scripts/deploy.sh` e leia a resposta. |
| Worker não imprime nada | Confira se ele está rodando e se o `CAMUNDA_URL` aponta para a porta certa. |
| `port is already allocated` | Troque a porta: `CAMUNDA_PORT=8090 docker compose up -d`. |

## Parar tudo

```bash
docker compose down     # para e remove o container (os dados em memória somem)
```
