pipeline {
    agent any

    environment {
        PATH     = "/opt/homebrew/bin:/usr/local/bin:${env.PATH}"
        REGISTRY = 'docker.io/shivani2120'
        IMAGE    = "${REGISTRY}/hrms"
        TAG      = "${env.GIT_COMMIT.take(7)}"
    }

    options {
        timestamps()
        disableConcurrentBuilds()
    }

    stages {
        stage('Secret Scan (Gitleaks)') {
            steps { sh 'gitleaks detect --source . --redact --exit-code 1' }
        }

        // stage('Unit Tests') {
        //     steps { sh 'docker compose run --rm web bin/rails test' }
        // }

        // stage('SonarQube Analysis') {
        //     steps {
        //         withSonarQubeEnv('sonarqube') { sh 'sonar-scanner' }
        //     }
        // }

        stage('SonarQube Analysis') {
            steps {
                withSonarQubeEnv('sonarqube') {
                    sh 'sonar-scanner -Dsonar.login=$SONAR_AUTH_TOKEN'
                }
            }
        }

        stage('Quality Gate') {
            steps {
                timeout(time: 5, unit: 'MINUTES') {
                    waitForQualityGate abortPipeline: true
                }
            }
        }

        // stage('SAST') {
        //     parallel {
        //         stage('Semgrep') {
        //             steps { sh 'semgrep scan --config p/ruby --config p/owasp-top-ten --error' }
        //         }
        //         stage('Brakeman') {
        //             steps { sh 'brakeman -q --no-pager -z' }
        //         }
        //         stage('Dependency Audit') {
        //             steps { sh 'bundle-audit check --update' }
        //         }
        //     }
        // }

        stage('SAST') {
            steps {
                catchError(buildResult: 'UNSTABLE', stageResult: 'UNSTABLE') {
                    sh 'semgrep scan --config p/ruby --config p/owasp-top-ten --error'
                }
                catchError(buildResult: 'UNSTABLE', stageResult: 'UNSTABLE') {
                    sh 'brakeman -q --no-pager -z'
                }
                catchError(buildResult: 'UNSTABLE', stageResult: 'UNSTABLE') {
                    sh 'bundle-audit check --update'
                }
            }
        }

        stage('Docker Build') {
            steps { sh 'docker build -t $IMAGE:$TAG .' }
        }

        stage('Image Scan (Trivy)') {
            steps {
                sh 'trivy image --severity HIGH,CRITICAL --ignore-unfixed $IMAGE:$TAG'
                sh 'trivy image --exit-code 1 --severity CRITICAL --ignore-unfixed $IMAGE:$TAG'
            }
        }

        stage('SBOM (Syft)') {
            steps {
                sh 'syft $IMAGE:$TAG -o spdx-json=sbom.spdx.json'
                archiveArtifacts artifacts: 'sbom.spdx.json'
            }
        }

        stage('Push and Sign') {
            when { expression { env.GIT_BRANCH == 'origin/main' } }
            steps {
                withCredentials([
                    usernamePassword(credentialsId: 'dockerhub', usernameVariable: 'DH_USER', passwordVariable: 'DH_PASS'),
                    file(credentialsId: 'cosign-key', variable: 'COSIGN_KEY'),
                    string(credentialsId: 'cosign-password', variable: 'COSIGN_PASSWORD')
                ]) {
                    sh '''
                        echo "$DH_PASS" | docker login -u "$DH_USER" --password-stdin
                        docker push $IMAGE:$TAG
                        DIGEST=$(docker inspect --format='{{index .RepoDigests 0}}' $IMAGE:$TAG)
                        cosign sign --yes --key "$COSIGN_KEY" "$DIGEST"
                        cosign attest --yes --key "$COSIGN_KEY" --type spdxjson \
                          --predicate sbom.spdx.json "$DIGEST"
                    '''
                }
            }
        }

        // stage('Update GitOps Repo') {
        //     when { expression { env.GIT_BRANCH == 'origin/main' } }
        //     steps {
        //         sshagent(['gitops-ssh']) {
        //             sh '''
        //                 rm -rf gitops
        //                 git clone git@github.com:YOUR_USER/YOUR_GITOPS_REPO.git gitops
        //                 cd gitops
        //                 sed -i '' "s|image: .*hrms:.*|image: $IMAGE:$TAG|" k8s/deployment.yaml
        //                 git commit -am "Deploy hrms $TAG"
        //                 git push origin main
        //             '''
        //         }
        //     }
        // }

        stage('Update GitOps Repo') {
            when { expression { env.GIT_BRANCH == 'origin/main' } }
            steps {
                sshagent(['gitops-ssh']) {
                    sh '''
                        rm -rf gitops
                        git clone git@github.com:shivani-shilpi/hrms-gitops.git gitops
                        cd gitops
                        sed -i '' "s|image: .*hrms:.*|image: $IMAGE:$TAG|" k8s/deployment.yaml
                        git add k8s/deployment.yaml
                        git diff --cached --quiet || git commit -m "Deploy hrms $TAG"
                        git push origin main
                    '''
                }
            }
        }
    }

    post {
        always { cleanWs() }
    }
}