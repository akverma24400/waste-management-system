# EcoTrack · Waste Management System

EcoTrack connects residents who report waste, administrators who schedule pickups, and collectors who complete them. A single Node.js service serves the web interface and Express API. MongoDB stores reports, photos, collection tasks, and audit events.

**[Quick start](#quick-start) · [Screenshots](#screenshots) · [Architecture](#architecture) · [CI/CD](#github-actions-and-ec2) · [Kubernetes](#local-kubernetes) · [AWS EKS](#amazon-eks-and-argo-cd) · [Monitoring](#monitoring) · [Troubleshooting](#troubleshooting)**

[![Resident dashboard after sign-in, showing the report action, status counters and recent reports](ecotrack-images/10-after-login.png)](ecotrack-images/10-after-login.png)

| Role          | What you can do                                                                                        |
| ------------- | ------------------------------------------------------------------------------------------------------ |
| Resident      | Register, submit a report with an optional photo, track progress, and edit or delete eligible reports. |
| Administrator | Review reports, approve or reject them, create collectors, assign pickups, and manage accounts.        |
| Collector     | View assigned work, start a pickup, record a blocker, resume the task, and mark it complete.           |

## Quick start

Choose **Docker Compose** to run the app and MongoDB together, or **Node.js** to develop and run tests. You can use either route without an AWS account.

> [!WARNING]
> Use an isolated development environment and sample data. [Server startup](backend/server.js) and the [user model](backend/models/User.js) contain demo account logic that can create or re-enable privileged accounts. Changing the environment variables alone cannot disable it. Remove both demo paths and rotate existing credentials before giving others access.

### 1. Clone and configure

Install Git. For Docker, install Docker Engine with the Compose plugin or Docker Desktop. For native development, use Node.js 22 with npm and a running MongoDB 7 instance or a dedicated MongoDB Atlas development database.

Run these commands in Bash or Git Bash. On Windows PowerShell, use `Copy-Item .env.example .env` for the copy step.

```bash
git clone https://github.com/akverma24400/waste-management-system.git
cd waste-management-system
cp .env.example .env
```

Open `.env` and replace the example `JWT_SECRET` with a private random value. Generate one with a password manager or run the command below and paste its output into the file.

```bash
node -p "require('node:crypto').randomBytes(32).toString('hex')"
```

<details>
<summary><strong>Environment variables and administrator setup</strong></summary>

| Variable                                            | Local value or purpose                                                                                                                                 |
| --------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `PORT`                                              | `3000`. Keep this value for the supplied container mappings.                                                                                           |
| `MONGODB_URI`                                       | Native default `mongodb://127.0.0.1:27017/ecotrack`. For Atlas, use a database user, allow the client network, and include a database name in the URI. |
| `JWT_SECRET`                                        | Required signing secret. Use the same value across replicas in one environment.                                                                        |
| `SESSION_NAME`                                      | Session cookie name, default `ecotrack_token`.                                                                                                         |
| `NODE_ENV`                                          | `development` for native local use. Both Compose files set `production`, which enables secure cookies.                                                 |
| `FRONTEND_URL`                                      | `http://localhost:3000` for local use. Match the origin you open, including scheme and port.                                                           |
| `BOOTSTRAP_ADMIN_NAME`, `BOOTSTRAP_ADMIN_EMAIL`     | Name and dedicated email for your local test administrator.                                                                                            |
| `BOOTSTRAP_ADMIN_PHONE`, `BOOTSTRAP_ADMIN_LOCATION` | Test contact details. Use at least seven characters for the phone number.                                                                              |
| `BOOTSTRAP_ADMIN_PASSWORD`                          | Unique test password of at least eight characters.                                                                                                     |
| `ECOTRACK_TEST_MONGODB_URI`                         | Optional integration database override. The database name must be `ecotrack_integration_test`.                                                         |

To exercise all three roles, set all five `BOOTSTRAP_ADMIN_*` values before starting the server. It syncs the administrator on connection and can overwrite the password on restart. Use a dedicated email. The separate `npm run create-admin` script is optional.

Keep `.env`, kubeconfigs, real Kubernetes Secrets, Terraform state and credentials out of Git. The repository provides [.env.example](.env.example) for reference.

</details>

### 2A. Run with Docker Compose

For a private local demo, change the app's port mapping in [docker-compose.yml](docker-compose.yml) from `"3000:3000"` to `"127.0.0.1:3000:3000"` before starting. The original mapping publishes on all host interfaces. See [Docker port publishing](https://docs.docker.com/engine/network/port-publishing/).

```bash
docker compose up -d --build
docker compose ps
docker compose logs --tail=50 app
```

Compose builds the [Dockerfile](Dockerfile), waits for MongoDB to become healthy, and starts the app. It overrides `MONGODB_URI` with `mongodb://mongo:27017/ecotrack` inside the Compose network. The `mongo_data` volume survives `docker compose down`.

### 2B. Run with Node.js

Start MongoDB first. If you prefer a disposable database on Docker and port 27017 is free, use the following command.

```bash
docker run -d --name ecotrack-dev-db -p 127.0.0.1:27017:27017 mongo:7
```

From the project root, install the locked dependencies and start the server.

```bash
npm ci
npm run dev
```

For a normal start without the file watcher, use `npm start`. The frontend needs no separate build or development server. Keep the demo host isolated because the Node server listens on all interfaces.

### 3. Verify the app

Open [EcoTrack](http://localhost:3000), then run the following in another terminal.

```bash
curl -fsS http://localhost:3000/api/health
curl -fsS http://localhost:3000/metrics
```

Look for **`"status":"ok"` and `"database":"connected"`**. A failed database connection returns HTTP 200 with `"status":"degraded"`, so check the JSON body. The health request also produces a sample for `ecotrack_api_requests_total`.

### 4. Try a pickup from start to finish

1. **Resident** — Register, sign in, and submit a waste report. Optionally attach one JPEG, PNG or WebP image up to 5 MB.
2. **Administrator** — Sign in with your configured test account, create a collector, approve the report, and assign it to the collector.
3. **Collector** — Sign in with the new account, open the assigned task, start the pickup, and mark it completed.
4. **Resident** — Reopen the report and check that its status changed.

Sign out between roles or use separate browser profiles so the session cookie for one role does not replace another.

## Screenshots

The images below come from [ecotrack-images](ecotrack-images/). Select a screenshot to see it at full size. The deployment sections include the corresponding infrastructure and monitoring screenshots.

| Public homepage                                                                                                                                         | Sign-in screen                                                                                                                          |
| ------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------- |
| [![EcoTrack homepage with report and registration actions](ecotrack-images/04-running-application-a.png)](ecotrack-images/04-running-application-a.png) | [![EcoTrack email and password login page](ecotrack-images/05-running-application-b.png)](ecotrack-images/05-running-application-b.png) |

<details>
<summary><strong>MongoDB Atlas cluster and connection activity</strong></summary>

[![MongoDB Atlas overview for the ecotrack cluster with connection and usage charts](ecotrack-images/06-Mongodb-Altes-connected.png)](ecotrack-images/06-Mongodb-Altes-connected.png)

The Atlas dashboard shows the hosted database used during development. The Compose examples use their own MongoDB 7 container.

</details>

## Architecture

[![EcoTrack architecture showing the EC2 workflow, Docker Hub, EKS, Argo CD, Prometheus and Grafana](ecotrack-images/EcoTrack-Architecture.svg)](ecotrack-images/EcoTrack-Architecture.svg)

The repository supports two independent release paths.

| Destination    | What starts it                                    | How the release reaches the application                                                                                                                           |
| -------------- | ------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Amazon EC2** | A maintainer runs a GitHub Actions workflow.      | Docker Buildx publishes the image to Docker Hub. After smoke tests, the workflow copies the production Compose file over SSH and deploys the commit-tagged image. |
| **Amazon EKS** | A change to the manifests in `k8s/eks` on `main`. | Argo CD syncs the desired state. Kubernetes pulls the image tag recorded in [deployment.yml](k8s/eks/deployment.yml) and rolls out two replicas.                  |

**Publishing a new image does not update EKS by itself.** Commit its tag to the EKS Deployment to release it. Terraform provisions the cluster separately.

### Repository guide

| Location                                                                                                | Contents                                                                                |
| ------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------- |
| [frontend/](frontend/)                                                                                  | HTML, CSS, browser JavaScript and role-specific dashboards                              |
| [backend/](backend/)                                                                                    | Express routes, controllers, middleware, Mongoose models, validation, scripts and tests |
| [.github/workflows/](.github/workflows/)                                                                | Entry workflows and reusable checks, image publishing and deployment jobs               |
| [Dockerfile](Dockerfile) · [Local Compose](docker-compose.yml) · [EC2 Compose](docker-compose-prod.yml) | Multi-stage Node.js 22 Alpine image, local build and remote image deployment            |
| [kind/](kind/) · [k8s/](k8s/)                                                                           | Local Kubernetes cluster, example Secret, Deployment, Service and autoscaler            |
| [terraform/environments/dev/](terraform/environments/dev/)                                              | Development VPC, IAM, EKS, managed nodes and add-ons                                    |
| [k8s/argocd/](k8s/argocd/) · [k8s/eks/](k8s/eks/)                                                       | Argo CD applications, EKS workload and ServiceMonitor                                   |
| [render.yaml](render.yaml)                                                                              | Separate Render service definition for a Node deployment                                |

## Tests and code quality

Run the checks from the project root after `npm ci`. Use a disposable MongoDB database. The smoke suite registers a test user, and the integration suite creates and cleans up its own records.

```bash
npm run lint
npm run format:check
npm test
npm run test:integration
```

| Check                                             | What it covers                                                                                                                   |
| ------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------- |
| ESLint and Prettier                               | JavaScript rules and repository formatting                                                                                       |
| [Smoke tests](backend/tests/smoke.test.js)        | Nine checks covering app metadata, health, homepage, sessions, uploads, protected pages, API permissions and cross-site requests |
| [Integration suite](backend/tests/integration.js) | Report creation, updates, deletion, photo access, admin permissions, collector assignment, task isolation and completion         |

The smoke suite uses `MONGODB_URI`. The integration suite defaults to `mongodb://127.0.0.1:27017/ecotrack_integration_test` and refuses other database names. The Compose database is internal, so host-side tests need a separate reachable database. Use `npm audit` to review dependency advisories.

## GitHub Actions and EC2

[![GitHub Actions run 41 showing the successful nine-job DevSecOps pipeline and secret scan summary](ecotrack-images/02-running-pipeline-visualization.png)](ecotrack-images/02-running-pipeline-visualization.png)

Run **#41** was triggered by a push. The current [DevSecOps](.github/workflows/devsecops.yml) and [CI](.github/workflows/ci.yml) workflows both use `workflow_dispatch`. To run either one, open **Actions → DevsecOps-pipeline** or **CI → Run workflow**, select the branch, and confirm. Both workflows can deploy to EC2.

| Stage              | Job and purpose                                                                                                                                |
| ------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------- |
| 1. Secrets         | [Gitleaks](.github/workflows/secret_scan.yml) scans the checked-out Git history.                                                               |
| 2. Style           | [ESLint and Prettier](.github/workflows/01-lint.yml) check code and formatting.                                                                |
| 3. Static analysis | [SonarQube](.github/workflows/sonar_scan.yml) analyzes the project configured in [sonar-project.properties](sonar-project.properties).         |
| 4. Dependencies    | [npm audit and OWASP Dependency-Check](.github/workflows/dependency_scan.yml) inspect packages and produce a dependency report.                |
| 5. Container scan  | [Trivy](.github/workflows/trivy_scan.yml) checks a local image for high and critical findings with fixes available.                            |
| 6. Publish         | [Docker Buildx](.github/workflows/02-docker_push.yml) rebuilds and pushes `<username>/ecotrack:latest` and a full Git SHA tag.                 |
| 7. Test            | [Node.js 22 and MongoDB 7](.github/workflows/03-test.yml) run `npm test` against the checked-out source.                                       |
| 8. Deploy          | [SSH and SCP](.github/workflows/04-deploy.yml) copy the Compose file, pull the SHA-tagged image, start the services and request `/api/health`. |
| 9. Runtime checks  | [OWASP ZAP](.github/workflows/dast.yml) runs a baseline scan against the deployed EC2 application.                                             |

The shorter CI workflow runs stages **2, 6, 7 and 8**. In the full workflow, Trivy findings and the ZAP scan are advisory. Review their reports even after a green run. Image publishing happens before the smoke tests, and neither workflow runs the integration suite.

<details>
<summary><strong>Configure the EC2 host and GitHub Actions secrets</strong></summary>

1. Prepare an isolated Ubuntu EC2 host with Docker Engine and the Compose plugin. The SSH user needs Docker access and write access to `/home/ubuntu/ecotrack`. The EKS Terraform environment does not create this standalone host.
2. Create `/home/ubuntu/ecotrack/.env` privately on the host. Set a unique `JWT_SECRET`, the intended `FRONTEND_URL`, and the required test administrator settings. The workflow copies only [docker-compose-prod.yml](docker-compose-prod.yml).
3. Ensure the runner can reach SSH and, for the ZAP job, the authorized test endpoint on port 3000. Use a controlled network. The current workflow targets HTTP and the app uses secure cookies in production mode.
4. In **Settings → Secrets and variables → Actions**, add the repository secrets below. Configure the Docker Hub repository and Sonar project for your account. The deploy script assumes the host can pull the image.

| Secret                                    | Value                                                                                  |
| ----------------------------------------- | -------------------------------------------------------------------------------------- |
| `DOCKERHUB_USERNAME`, `DOCKERHUB_TOKEN`   | Docker Hub account and a token permitted to push the image                             |
| `EC2_HOST`, `EC2_USERNAME`, `EC2_SSH_KEY` | Reachable hostname or IP without a URL scheme, SSH username and deployment private key |
| `SONAR_HOST_URL`, `SONAR_TOKEN`           | Sonar service URL and project analysis token for the full workflow                     |

After deployment, verify the containers and database status on the host.

```bash
cd /home/ubuntu/ecotrack
docker ps
curl -fsS http://127.0.0.1:3000/api/health
```

[![Job durations and completion checks for the full DevSecOps pipeline](ecotrack-images/01-final-DevSecOps-complete-Pipeline.png)](ecotrack-images/01-final-DevSecOps-complete-Pipeline.png)

[![EC2 terminal showing the SHA-tagged EcoTrack app, MongoDB 7 container and local HTTP response](ecotrack-images/03-running-docker-container.png)](ecotrack-images/03-running-docker-container.png)

</details>

## Local Kubernetes

The [kind configuration](kind/kind-config.yaml) defines one control-plane node and two workers. Install Docker, kind and kubectl. Run each section from the repository root unless a command changes directories.

```bash
kind create cluster --name ecotrack --config kind/kind-config.yaml
kubectl config current-context
kubectl get nodes
```

### Cluster prerequisites

For **each** target cluster, check the current context, create the namespace and provide a private `ecotrack-secrets` Secret. Start with the template below once, then supply separate credentials for each environment.

```bash
kubectl apply -f k8s/01-namespace.yml
cp k8s/03-ecotrack-secrets.example.yml k8s/03-ecotrack-secrets.yml
```

Edit the ignored copy. Replace `JWT_SECRET` and `MONGODB_URI` with real development values. Use a database reachable from the pods, such as a dedicated Atlas database. Inside a pod, `127.0.0.1` refers to that pod. These manifests do not install MongoDB.

```bash
kubectl apply -f k8s/03-ecotrack-secrets.yml
kubectl -n ecotrack get secret ecotrack-secrets
```

### Deploy to kind

The following commands use the numbered local manifests. The standalone example Pod and the EKS directory are separate deployment options. Before applying, review the [image reference](k8s/05-ecotrack-deployment.yml) and choose a trusted tag.

```bash
kubectl apply -f k8s/04-ecotrack-configmap.yml
kubectl apply -f k8s/05-ecotrack-deployment.yml
kubectl apply -f k8s/06-ecotrack-service.yml
kubectl -n ecotrack rollout status deployment/ecotrack-deployment
kubectl -n ecotrack get pods,svc
kubectl -n ecotrack port-forward svc/ecotrack-service 8081:80
```

Keep the terminal open and visit [localhost:8081](http://localhost:8081). The service maps port 80 to container port 3000. Its NodePort is 30080. The kind host mapping for 8080 targets node port 80, so use the port-forward for this configuration.

<details>
<summary><strong>Local service, browser and autoscaling screenshots</strong></summary>

[![Two running pods and an active port-forward to the EcoTrack NodePort service](ecotrack-images/07-service-with-portforward.png)](ecotrack-images/07-service-with-portforward.png)

[![EcoTrack homepage served from the local cluster through localhost port 8081](ecotrack-images/08-port-forward-service-8081.png)](ecotrack-images/08-port-forward-service-8081.png)

For optional autoscaling, first check that a resource metrics provider such as Metrics Server is working. The [HPA](k8s/07-ecotrack-hpa.yml) targets 50% CPU and 70% memory utilization with 2–10 replicas.

```bash
kubectl top pods -n ecotrack
kubectl apply -f k8s/07-ecotrack-hpa.yml
kubectl -n ecotrack get hpa
```

[![kind cluster showing two ready replicas and measured CPU and memory utilization for the HPA](ecotrack-images/09-final-working-kind-cluster.png)](ecotrack-images/09-final-working-kind-cluster.png)

</details>

## Amazon EKS and Argo CD

[![Argo CD reporting Healthy and Synced with the EcoTrack service, deployment, replica set and pods](ecotrack-images/11-ArgoCD-Deployment.png)](ecotrack-images/11-ArgoCD-Deployment.png)

The [development Terraform configuration](terraform/environments/dev/main.tf) creates a VPC with two public subnets in different Availability Zones, an internet gateway, routing, IAM roles, an EKS cluster, a managed node group, VPC CNI, CoreDNS and kube-proxy. The [defaults](terraform/environments/dev/variables.tf) select `us-west-2`, cluster `ecotrack-eks` and one desired `t3.medium` node.

> [!IMPORTANT]
> AWS resources incur charges. Review the plan and account before applying it. Keep the local Terraform state safe for cleanup. The default node group may need more capacity for Argo CD and the monitoring stack.

<details>
<summary><strong>1. Provision the development cluster</strong></summary>

Install Terraform, the AWS CLI and kubectl. Use an authorized AWS identity. Run Terraform from the development directory, which contains the resources.

```bash
aws sts get-caller-identity
cd terraform/environments/dev
terraform init
terraform validate
```

Create an ignored `terraform.tfvars` file here. Replace the documentation address below with the trusted public egress address of your workstation or management host. The EKS API endpoint has public access restricted to the configured CIDRs.

```hcl
cluster_endpoint_public_access_cidrs = ["203.0.113.10/32"]
```

```bash
terraform plan -out=ecotrack.tfplan
```

Review the saved plan. When ready to create the resources, apply it and [configure kubectl for EKS](https://docs.aws.amazon.com/eks/latest/userguide/create-kubeconfig.html). Adjust the region and name if you changed the defaults.

```bash
terraform apply ecotrack.tfplan
aws eks update-kubeconfig --region us-west-2 --name ecotrack-eks
kubectl config current-context
kubectl get nodes
cd ../../..
```

Repeat the [cluster prerequisites](#cluster-prerequisites) in the **EKS context** with EKS-specific credentials. The Argo CD app expects the `ecotrack` namespace and Secret to exist.

</details>

<details>
<summary><strong>2. Install Argo CD and synchronize both applications</strong></summary>

For a fresh cluster, follow the [Argo CD installation guide](https://argo-cd.readthedocs.io/en/stable/getting_started/). Skip installation if Argo CD already runs in the cluster. Review the manifest and pin a tested version for repeatable installs.

```bash
kubectl create namespace argocd
kubectl apply -n argocd --server-side -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
kubectl -n argocd rollout status deployment/argocd-server
kubectl -n argocd get pods
```

The [monitoring application](k8s/argocd/monitoring.yml) installs the `kube-prometheus-stack` Helm chart in the `monitoring` namespace. Apply it first so the ServiceMonitor resource type exists when EcoTrack syncs.

```bash
kubectl apply -f k8s/argocd/monitoring.yml
kubectl -n argocd get applications
kubectl get crd servicemonitors.monitoring.coreos.com
```

Wait until the CRD exists. If you forked this repository, first change `spec.source.repoURL` in [application.yml](k8s/argocd/application.yml) to your own fork. Check the image repository and tag in your fork's EKS Deployment as well.

```bash
kubectl apply -f k8s/argocd/application.yml
kubectl -n argocd get applications
kubectl -n ecotrack get deploy,pods,svc,servicemonitor
kubectl -n ecotrack rollout status deployment/ecotrack-deployment
kubectl -n ecotrack port-forward svc/ecotrack-service 8081:80
```

Allow time for Argo CD to create the Deployment. Look for **Synced** and **Healthy**. Check [the forwarded health endpoint](http://localhost:8081/api/health) separately because the Kubernetes probes check TCP connectivity. The EKS Service is a `ClusterIP` with no public ingress in these manifests.

To open the Argo CD UI, run `kubectl -n argocd port-forward svc/argocd-server 8080:443` in another terminal and visit [https://localhost:8080](https://localhost:8080). Use another local port if kind occupies 8080. Follow the official guide for first sign-in.

</details>

### Release or roll back an image

1. Confirm that Docker Hub contains the desired commit tag for `akash24400/ecotrack` or your own image repository.
2. Change the `image:` field in [k8s/eks/deployment.yml](k8s/eks/deployment.yml). Commit the manifest change and merge it into the branch watched by Argo CD.
3. Watch the sync and rollout. The Deployment requests two replicas with `maxSurge: 1` and `maxUnavailable: 0`. Verify the health response and the running image.
4. To roll back, revert the manifest change in Git. Argo CD self-healing can undo direct edits made to the live Deployment.

## Monitoring

[Express instrumentation](backend/app.js) uses `prom-client` to count completed API requests by HTTP method and response status. The [ServiceMonitor](k8s/eks/servicemonitor.yml) selects the service labeled `app: ecotrack` and configures a scrape of `/metrics` every 30 seconds.

Run `kubectl -n monitoring get svc` to confirm the actual service names. Start each port-forward in its own terminal on the machine where you will open the browser.

```bash
kubectl -n monitoring port-forward svc/monitoring-kube-prometheus-prometheus 19090:9090
```

```bash
kubectl -n monitoring port-forward svc/monitoring-grafana 3001:80
```

### Prometheus

Make several requests to the forwarded EcoTrack API over a few scrape intervals. In [Prometheus](http://localhost:19090), run the same query shown below to graph **requests per minute by HTTP status**. The two-minute range smooths the rate, and multiplying by 60 converts requests per second to requests per minute.

```promql
60 * sum by (status_code) (
  rate(ecotrack_api_requests_total{namespace="ecotrack"}[2m])
)
```

[![Prometheus graph of EcoTrack API requests per minute grouped by HTTP response status](ecotrack-images/13-prometheus-Query.png)](ecotrack-images/13-prometheus-Query.png)

### Grafana

Open [Grafana](http://localhost:3001) using the credentials configured for your Helm release. Select the Kubernetes namespace resource dashboard and choose `ecotrack` to inspect CPU and memory. To visualize application traffic separately, add a time-series panel using the Prometheus data source and the query above.

[![Grafana Kubernetes namespace dashboard showing EcoTrack CPU and memory utilization by pod](ecotrack-images/12-grafana-dashboard.png)](ecotrack-images/12-grafana-dashboard.png)

## API reference

The browser uses a JWT in an HTTP-only, SameSite=Lax cookie. Public registration creates a resident. Protected routes verify authentication and role permissions on the server.

<details>
<summary><strong>Endpoints by role</strong></summary>

| Access                             | Method and path                                                                       | Purpose                                                             |
| ---------------------------------- | ------------------------------------------------------------------------------------- | ------------------------------------------------------------------- |
| Public                             | `GET /api/health` · `GET /metrics`                                                    | Health and database status, Prometheus metrics                      |
| Public                             | `POST /api/auth/register` · `POST /api/auth/login` · `POST /api/auth/logout`          | Register, sign in or clear a session                                |
| Public                             | `POST /api/auth/forgot-password` · `POST /api/auth/reset-password-token`              | Password reset request and token flow                               |
| Signed in                          | `GET /api/auth/me` · `POST /api/auth/change-password`                                 | Current user and password change                                    |
| Resident                           | `POST /api/reports`                                                                   | Create a report with optional multipart field `image`               |
| Resident or admin                  | `GET /api/reports` · `PUT /api/reports/:id` · `DELETE /api/reports/:id`               | List, edit or delete reports subject to ownership and status checks |
| Owner, assigned collector or admin | `GET /api/reports/:id/image`                                                          | Read a report photo                                                 |
| Admin                              | `GET /api/admin/stats` · `GET /api/admin/reports` · `GET /api/admin/collections`      | Dashboard, report review and collection tracking                    |
| Admin                              | `GET /api/admin/users` · `PATCH /api/admin/users/:id` · `DELETE /api/admin/users/:id` | Manage user records                                                 |
| Admin                              | `PATCH /api/admin/users/:id/status` · `POST /api/admin/collectors`                    | Change account status and create collectors                         |
| Admin                              | `POST /api/admin/users/:id/reset-password` · `POST /api/auth/reset-password`          | Administrative password resets                                      |
| Admin                              | `PATCH /api/admin/reports/:id/status`                                                 | Approve, reject or assign a report                                  |
| Collector                          | `GET /api/collector/tasks` · `PATCH /api/collector/tasks/:id/status`                  | List assigned work and update progress                              |

See the [route definitions](backend/routes/) and [validators](backend/validators/) for request fields and access rules.

</details>

## Troubleshooting

| Symptom                                           | What to check                                                                                                                           |
| ------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------- |
| Server stops with a JWT error                     | Set a private `JWT_SECRET` and restart. Recreate the Compose app after changing its environment.                                        |
| Homepage loads but sign-in fails                  | Read `/api/health`. Check MongoDB connectivity, Atlas network access and the URI. The server retries after a failed initial connection. |
| Login succeeds but the browser returns to sign-in | Check the origin and cookie. Production mode sets a secure cookie. Use HTTPS for remote access.                                         |
| `CreateContainerConfigError`                      | Run `kubectl -n ecotrack describe pods`. Check for `ecotrack-config` and `ecotrack-secrets` in the same namespace.                      |
| `ImagePullBackOff`                                | Verify the Docker Hub repository, tag, network and registry access.                                                                     |
| Port already in use                               | Stop your previous forward or change only the local number, for example `19091:9090`.                                                   |
| Missing ServiceMonitor type                       | Wait for the monitoring application and its CRDs, then sync EcoTrack again.                                                             |
| Prometheus graph is empty                         | Check targets, the service labels and the `release: monitoring` label. Generate API traffic and wait for multiple samples.              |
| Pods stay Pending                                 | Inspect scheduling events with `kubectl -n ecotrack describe pods` and check available node capacity.                                   |

## Cleanup

Stop port-forwards and foreground development servers with **Ctrl+C**. Use only the commands for resources you created.

| Environment                       | Cleanup                                                                                                                                                                                  |
| --------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Local Compose                     | `docker compose down` stops the stack and retains the database volume.                                                                                                                   |
| Optional local test database      | `docker stop ecotrack-dev-db` stops the standalone container.                                                                                                                            |
| kind                              | `kind delete cluster --name ecotrack` removes that local cluster.                                                                                                                        |
| EC2                               | From `/home/ubuntu/ecotrack`, use `docker compose -f docker-compose-prod.yml down` with the Docker Hub username set. Manage the instance and its storage separately.                     |
| Terraform development environment | Confirm the AWS identity, region and state. From `terraform/environments/dev`, review `terraform plan -destroy`. Run `terraform destroy` only when you intend to remove those resources. |

Check for any separately created AWS resources and Atlas databases after teardown. Back up data you need before deleting storage.

## Before public deployment

- Remove demo authentication and automatic privileged-account resets. Review password recovery, rotate credentials and test each role again.
- Use HTTPS, limit access to management endpoints and metrics, and keep secrets outside the repository.
- Review the uploaded photo retention policy and add file scanning appropriate to the deployment. The current implementation stores image data in MongoDB.
- Review security reports and decide which findings should block a release. Consider running integration tests before publishing and promoting the exact image that passed the scan.
- Replace placeholder privacy and terms content with reviewed policies for the deployment.

## Contributing

Create a branch, describe the change, and run the [local checks](#tests-and-code-quality) before opening a pull request. Include screenshots for visible changes and remove any sensitive details.

**Project repository** · [akverma24400/waste-management-system](https://github.com/akverma24400/waste-management-system)
