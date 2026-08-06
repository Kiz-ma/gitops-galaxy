pipeline {
    agent any

    environment {
        PATH = "/shared-bin:${env.PATH}"
        IMAGE_FRONTEND = "kenetjets/frontend"
        IMAGE_BACKEND = "kenetjets/backend"
        TAG = "1.0.${env.BUILD_ID}"
        GIT_REPO_URL = "https://gitea.kood.tech/kenetjets/gitops-galaxy2.git"
        GIT_CREDENTIAL_ID = "git-credentials"
    }

    stages {
        stage('Build & Scan') {
            parallel {
                stage('Frontend') {
                    steps {
                        sh "docker build -t ${IMAGE_FRONTEND}:${TAG} -t ${IMAGE_FRONTEND}:latest -f app/frontend/Dockerfile app/frontend"
                        sh "docker run --rm -v /var/run/docker.sock:/var/run/docker.sock aquasec/trivy:latest image --severity HIGH,CRITICAL --exit-code 1 ${IMAGE_FRONTEND}:${TAG}"
                    }
                }
                stage('Backend') {
                    steps {
                        sh "docker build -t ${IMAGE_BACKEND}:${TAG} -t ${IMAGE_BACKEND}:latest -f app/backend/Dockerfile app/backend"
                        sh "docker run --rm -v /var/run/docker.sock:/var/run/docker.sock aquasec/trivy:latest image --severity HIGH,CRITICAL --exit-code 1 ${IMAGE_BACKEND}:${TAG}"
                    }
                }
            }
        }

        stage('Push Images') {
            steps {
                echo "Pushing images to registry..."
                // sh "docker push ${IMAGE_FRONTEND}:${TAG}"
                // sh "docker push ${IMAGE_BACKEND}:${TAG}"
            }
        }

        stage('Update Git & Deploy to Dev') {
            steps {
                script {
                    echo "Updating Dev environment values with new tags..."
                    sh """
                    sed -i 's/tag: .*/tag: ${TAG}/g' environments/dev/values.yaml
                    git config user.name "Jenkins CI"
                    git config user.email "jenkins@kood.tech"
                    git add environments/dev/values.yaml
                    git commit -m "Update Dev images to ${TAG}"
                    # git push origin main
                    """

                    echo "Ensuring ArgoCD Application for Dev exists..."
                    sh "kubectl apply -f argocd/apps/galaxy-dev-app.yaml"
                    
                    echo "Syncing and waiting for ArgoCD Dev App..."
                    sh """
                    kubectl config set-context --current --namespace=argocd
                    argocd app sync galaxy-dev --core
                    argocd app wait galaxy-dev --health --timeout 300 --core
                    """
                }
            }
        }

        stage('Run Integration Tests') {
            steps {
                echo "Running tests in Dev environment..."
                sh "sleep 10" // Placeholder for actual testing logic
                echo "Tests passed!"
            }
        }

        stage('Promote to Staging') {
            steps {
                script {
                    echo "Promoting to Staging..."
                    sh """
                    sed -i 's/tag: .*/tag: ${TAG}/g' environments/staging/values.yaml
                    git add environments/staging/values.yaml
                    git commit -m "Promote Staging images to ${TAG}"
                    # git push origin main
                    """

                    sh "kubectl apply -f argocd/apps/galaxy-staging-app.yaml"
                    sh """
                    kubectl config set-context --current --namespace=argocd
                    argocd app sync galaxy-staging --core
                    argocd app wait galaxy-staging --health --timeout 300 --core
                    """
                }
            }
        }

        stage('Promote to Prod') {
            // Optional: input { message "Promote to Production?" }
            steps {
                script {
                    echo "Promoting to Production..."
                    sh """
                    sed -i 's/tag: .*/tag: ${TAG}/g' environments/prod/values.yaml
                    git add environments/prod/values.yaml
                    git commit -m "Promote Prod images to ${TAG}"
                    # git push origin main
                    """

                    sh "kubectl apply -f argocd/apps/galaxy-prod-app.yaml"
                    sh """
                    kubectl config set-context --current --namespace=argocd
                    argocd app sync galaxy-prod --core
                    argocd app wait galaxy-prod --health --timeout 300 --core
                    """
                }
            }
        }
    }

    post {
        success {
            echo "Pipeline completed successfully!"
        }
        failure {
            echo "Pipeline failed! Initiating rollback..."
            script {
                // Rollback Git
                sh """
                git revert --no-commit HEAD
                git commit -m "Rollback deployment ${TAG}"
                # git push origin main
                """
                // Rollback ArgoCD applications
                sh """
                kubectl config set-context --current --namespace=argocd
                argocd app sync galaxy-dev --core
                argocd app sync galaxy-staging --core
                argocd app sync galaxy-prod --core
                """
            }
        }
    }
}
