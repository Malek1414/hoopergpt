# FollowCam training image: NVIDIA PyTorch (ARM64, CUDA) plus the Python deps the pipeline needs.
# ultralytics pulls in the GUI build of OpenCV, which needs X libraries this image lacks; swap in the headless build.
FROM nvcr.io/nvidia/pytorch:26.09-py3
RUN pip install --no-cache-dir "ultralytics==8.4.*" transformers roboflow pyyaml pillow imageio-ffmpeg \
 && (pip uninstall -y opencv-python opencv-contrib-python || true) \
 && pip install --no-cache-dir --force-reinstall --no-deps opencv-python-headless
