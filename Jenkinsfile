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
