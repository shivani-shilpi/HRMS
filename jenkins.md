1. Install and start Jenkins on your Mac

bash
brew install jenkins-lts
brew services start jenkins-lts

Open http://localhost:8080. The first-time admin password is here:

bash
cat ~/.jenkins/secrets/initialAdminPassword

Install the suggested plugins and create your admin user.

2. Make sure your code is on GitHub

Your repo must be pushed first (see the previous step). Jenkins pulls from it.

3. Add GitHub access in Jenkins

Go to Manage Jenkins → Credentials → Add Credentials. For an SSH remote like yours, use "SSH Username with private key" and paste your private key. For HTTPS, use a GitHub personal access token instead.

4. Add a Jenkinsfile to the root of your project

groovy
pipeline {
    agent any

    stages {
        stage('Checkout') {
            steps {
                checkout scm
            }
        }
        stage('Build') {
            steps {
                sh 'echo "replace with your build command"'
            }
        }
        stage('Test') {
            steps {
                sh 'echo "replace with your test command"'
            }
        }
        stage('Deploy') {
            steps {
                sh 'echo "replace with your deploy command"'
            }
        }
    }
}

Commit and push it:

bash
git add Jenkinsfile
git commit -m "Add Jenkinsfile"
git push

5. Create the pipeline job

New Item → name it HRMS → Pipeline.
Under Pipeline, choose "Pipeline script from SCM" → Git.
Enter your repo URL, select your credentials, and set the branch (*/main).
Save, then click Build Now.

6. Optional: auto-deploy on every push

Add a GitHub webhook pointing to your Jenkins URL. Jenkins on localhost isn't reachable from GitHub, so you'd need a tool like ngrok, or simply use "Poll SCM" in the job settings.

What is your project built with (.NET, Java/Spring Boot, Node, Python), and where do you want to deploy it (your own server, AWS, Docker, or just locally)? With that I can fill in the actual build and deploy stages.

CICD using jenkins

CI/CD in Jenkins means every push to GitHub automatically triggers build and test (CI), and a successful build on main deploys (CD). Here's a complete setup, assuming a Docker-based deploy, which works for almost any stack.

1. Trigger the pipeline automatically

Jenkins on your Mac isn't reachable from GitHub, so pick one:

Poll SCM (simplest): in the job, tick "Poll SCM" and set H/2 * * * * to check every ~2 minutes.
Webhook (instant): expose Jenkins with ngrok http 8080, then in GitHub go to Settings → Webhooks and add https://<ngrok-url>/github-webhook/. In the job, tick "GitHub hook trigger for GITScm polling".

2. Full CI/CD Jenkinsfile

groovy
pipeline {
    agent any

    environment {
        IMAGE_NAME = 'hrms'
        IMAGE_TAG  = "${env.BUILD_NUMBER}"
    }

    options {
        timestamps()
        disableConcurrentBuilds()
        buildDiscarder(logRotator(numToKeepStr: '10'))
    }

    stages {
        stage('Checkout') {
            steps { checkout scm }
        }

        stage('Build') {
            steps { sh 'echo "BUILD COMMAND HERE"' }
        }

        stage('Test') {
            steps { sh 'echo "TEST COMMAND HERE"' }
        }

        stage('Docker Build') {
            steps {
                sh 'docker build -t $IMAGE_NAME:$IMAGE_TAG -t $IMAGE_NAME:latest .'
            }
        }

        stage('Approval') {
            when { branch 'main' }
            steps {
                input message: 'Deploy to production?'
            }
        }

        stage('Deploy') {
            when { branch 'main' }
            steps {
                sh '''
                    docker stop hrms || true
                    docker rm hrms || true
                    docker run -d --name hrms -p 8081:8080 $IMAGE_NAME:latest
                '''
            }
        }
    }

    post {
        success { echo 'Pipeline succeeded' }
        failure { echo 'Pipeline failed' }
        always  { cleanWs() }
    }
}

Notes on this file:

Every branch runs Build and Test (CI). Only main reaches Approval and Deploy (CD).
The when { branch 'main' } condition only works in a Multibranch Pipeline job (New Item → Multibranch Pipeline), so use that type instead of a plain Pipeline.
Remove the Approval stage if you want fully automatic deploys.

3. Replace the build and test placeholders for your stack

Stack	Build	Test
.NET	dotnet build	dotnet test
Maven (Spring Boot)	mvn clean package -DskipTests	mvn test
Node	npm ci && npm run build	npm test
Python	pip install -r requirements.txt	pytest

4. Prerequisites on the Jenkins machine

Docker Desktop installed and running. Jenkins also needs permission to use it, and brew services runs Jenkins as your user, so it usually works.
Your stack's SDK on the machine (for example brew install maven or brew install node).
A Dockerfile in the project root. If you don't have one, tell me your stack and I'll write it.

5. Deploying to a remote server instead

Replace the Deploy stage with SSH, using Jenkins credentials (install the "SSH Agent" plugin):

sshagent(['server-ssh-key']) {
    sh 'ssh user@your-server "cd /app && docker compose pull && docker compose up -d"'
}


-----
## ngrok setup

authtoken 3N6nh4qPHSvtGk19w3Lm5cD43Fb_5o4QMNbqFa5n3HPUqkKKT


ngrok isn't installed yet. Install it with Homebrew:

bash
brew install ngrok

If brew isn't found either, install Homebrew first from https://brew.sh.

Then connect your ngrok account (required, it's free)

Sign up at https://dashboard.ngrok.com/signup.
Copy your authtoken from the dashboard (Getting Started → Your Authtoken).
Register it:
bash
ngrok config add-authtoken YOUR_TOKEN

Start the tunnel

Make sure Jenkins is running first:

bash
brew services list

If jenkins-lts isn't listed as started:

bash
brew services start jenkins-lts

Then, in a separate terminal tab (keep it open, since closing it stops the tunnel):

bash
ngrok http 8080

You'll see a line like:

Forwarding   https://abcd-1234.ngrok-free.app -> http://localhost:8080

Use that URL for the GitHub webhook

In your GitHub repo, go to Settings → Webhooks → Add webhook.
Payload URL: https://abcd-1234.ngrok-free.app/github-webhook/ (keep the trailing slash).
Content type: application/json.
Event: "Just the push event". Save.
In your Jenkins job, tick "GitHub hook trigger for GITScm polling".

Things to know

On the free plan, the ngrok URL changes every time you restart ngrok, so you'd need to update the GitHub webhook each time. You can claim a free static domain in the ngrok dashboard (Domains) and start with ngrok http --url=your-domain.ngrok-free.app 8080 to avoid this.
The tunnel exposes your Jenkins to the internet. Keep your Jenkins admin password strong and don't leave the tunnel running when you're not using it.
Webhooks need write access to the repo's settings. If the repo belongs to mmchavda and you aren't a collaborator, you can't add one. In that case use "Poll SCM" (H/2 * * * *) instead, which needs no ngrok at all.

## Webhook URL updates

The webhook URL only depends on ngrok, not on your code. You can push as many commits as you like and the same URL keeps working.

When you DO need to update it

The URL changes only when the ngrok address changes. On the free plan that happens when:

you stop ngrok (close the terminal or press Ctrl+C) and start it again
you restart your Mac
the ngrok session expires

If you run ngrok http 8080 again and the Forwarding line shows a different address, update the webhook in GitHub (repo → Settings → Webhooks → Edit → Payload URL).

How to avoid updating it every time

Your URL, harmonica-cork-distance.ngrok-free.dev, looks like a free static domain that ngrok assigned to your account. If so, start ngrok with it explicitly and the address stays the same:

bash
ngrok http --url=harmonica-cork-distance.ngrok-free.dev 8080

You can see your domains in the ngrok dashboard under Domains. Without the --url flag, ngrok may hand out a random address instead.

Checklist before you push

Jenkins is running: brew services list
ngrok is running in a terminal tab (keep it open)
The Forwarding address matches the one in the GitHub webhook

If the webhook stops working, open GitHub → Webhooks → Recent Deliveries. A timeout or "502" there usually means ngrok isn't running.

Also keep in mind: when your Mac sleeps or shuts down, ngrok stops, and pushes made during that time won't trigger a build. Once you're ready for the pipeline to run all the time, Jenkins should move to a server with its own permanent address, and ngrok won't be needed.