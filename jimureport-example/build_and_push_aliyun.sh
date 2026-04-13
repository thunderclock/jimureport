#!/bin/bash

# ==========================================
# 阿里云镜像仓库推送脚本
# ==========================================

# 请根据你的阿里云实际情况修改以下变量
ALIYUN_REGION="cn-hangzhou" # 你的仓库所在地域，如 cn-shanghai, cn-beijing, cn-shenzhen 等
ALIYUN_REGISTRY="registry.${ALIYUN_REGION}.aliyuncs.com"
NAMESPACE="zl_dataplatform" # 你的命名空间
IMAGE_NAME="jimureport" # 你的镜像名称
VERSION_TAG="v2.3.0-fangcang" # 你的镜像版本/标签，如 v1.0.0, latest 等

# ------------------------------------------

# 拼接完整的镜像名称
FULL_IMAGE_NAME="${ALIYUN_REGISTRY}/${NAMESPACE}/${IMAGE_NAME}:${VERSION_TAG}"
LOCAL_IMAGE_NAME="${IMAGE_NAME}:${VERSION_TAG}"

# 确保使用 Java 17 编译
if [ -x "/usr/libexec/java_home" ]; then
    # macOS
    export JAVA_HOME=$(/usr/libexec/java_home -v 17 2>/dev/null || echo "${JAVA_HOME}")
elif [ -z "${JAVA_HOME}" ] || [ ! -d "${JAVA_HOME}" ]; then
    # Linux: 尝试常见 Java 17 路径
    for jdk in /usr/lib/jvm/java-17-openjdk* /usr/lib/jvm/java-17*; do
        if [ -d "$jdk" ]; then
            export JAVA_HOME="$jdk"
            break
        fi
    done
fi
if [ -z "${JAVA_HOME}" ] || [ ! -d "${JAVA_HOME}" ]; then
    echo "⚠️  请确保已安装 Java 17 并设置 JAVA_HOME"
    exit 1
fi
# 将 Java 17 的 bin 置于 PATH 最前，确保 java/mvn 使用 Java 17 而非系统默认的 Java 8
export PATH="${JAVA_HOME}/bin:${PATH}"
echo "使用 Java: ${JAVA_HOME}"
java -version 2>&1 | head -n 1

echo "📦 开始 Maven 编译打包 ..."
# 0. Maven 编译
mvn clean package -DskipTests
if [ $? -ne 0 ]; then
    echo "❌ Maven 编译失败，中止发布！"
    exit 1
fi
echo "✅ Maven 编译成功"

echo "🚀 开始构建本地 Docker 镜像: ${LOCAL_IMAGE_NAME} ..."
# 1. 编译构建本地镜像
docker build -t ${LOCAL_IMAGE_NAME} .

# 检查构建是否成功
if [ $? -ne 0 ]; then
    echo "❌ 镜像构建失败，中止发布！"
    exit 1
fi

echo "🏷️  开始给镜像打 Tag: ${FULL_IMAGE_NAME} ..."
# 2. 给镜像打上阿里云仓库的 tag
docker tag ${LOCAL_IMAGE_NAME} ${FULL_IMAGE_NAME}

# 提示登录（如果还没有登录的话可以通过 `docker login` 登录）
echo "ℹ️  注意：推送前请确保已经登录阿里云镜像仓库。"
echo "登录命令示例：docker login --username=你的阿里云账号 ${ALIYUN_REGISTRY}"
echo "⏳ 开始推送镜像到阿里云仓库: ${FULL_IMAGE_NAME} ..."

# 3. 推送镜像到阿里云
docker push ${FULL_IMAGE_NAME}

# 检查推送是否成功
if [ $? -eq 0 ]; then
    echo "✅ 镜像推送成功！"
    echo "👉 你的镜像地址是: ${FULL_IMAGE_NAME}"
else
    echo "❌ 镜像推送失败，请检查网络或登录状态！"
    exit 1
fi
